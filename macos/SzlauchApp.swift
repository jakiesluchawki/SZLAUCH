import AppKit
import Combine
import CoreText
import CoreLocation
import CoreWLAN
import Darwin
import MapKit
import Network
import ServiceManagement
import SwiftUI
import SystemConfiguration

private enum BrandFonts {
    static let names = ["Romie-Regular", "Roobert-Regular", "Roobert-Bold"]

    static func register(in bundle: Bundle = .main) {
        for name in names {
            guard let url = bundle.url(forResource: name, withExtension: "otf", subdirectory: "Fonts") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func interface(size: CGFloat, bold: Bool = false) -> NSFont {
        NSFont(name: bold ? "Roobert-Bold" : "Roobert-Regular", size: size)
            ?? NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }

    static func heading(_ size: CGFloat) -> Font {
        if let font = NSFont(name: "Romie-Regular", size: size) { return Font(font) }
        return .system(size: size, weight: .regular, design: .serif)
    }

    static func selfTestFailures(requireBundled: Bool) -> [String] {
        var failures: [String] = []
        for name in names {
            let url = Bundle.main.url(forResource: name, withExtension: "otf", subdirectory: "Fonts")
            if requireBundled && url == nil { failures.append("brak fontu w aplikacji: \(name)") }
            if url != nil && NSFont(name: name, size: 12) == nil {
                failures.append("font nie został zarejestrowany: \(name)")
            }
        }
        if interface(size: 12).pointSize != 12 { failures.append("nieprawidłowy rozmiar fontu interfejsu") }
        return failures
    }
}

private extension Font {
    static func brand(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        if design == .monospaced { return .system(size: max(9, size), weight: weight, design: design) }
        return Font(BrandFonts.interface(size: max(9.5, size), bold: weight == .bold || weight == .semibold))
    }
}

private enum LegacySettingsMigration {
    private static let completedKey = "migration-v1.pulse-bar-settings"
    private static let legacyBundleIdentifier = "local.codex.pulse-bar"

    static func run() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: completedKey) else { return }

        if let legacyValues = defaults.persistentDomain(forName: legacyBundleIdentifier) {
            for (key, value) in legacyValues where defaults.object(forKey: key) == nil {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: completedKey)
    }
}

private enum RetiredQuotaCleanup {
    private static let completedKey = "cleanup-v1.retired-mobile-quota"
    private static let removedKeys = [
        "daily-metered-v1.day",
        "daily-metered-v1.download",
        "daily-metered-v1.upload",
        "mobile-quota-v1.baseline-remaining",
        "mobile-quota-v1.used-since-update",
        "mobile-quota-v1.billing-start-day"
    ]

    static func run() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: completedKey) else { return }
        removedKeys.forEach(defaults.removeObject(forKey:))
        defaults.set(true, forKey: completedKey)
    }
}

private enum RuntimeMode {
    static var isSnapshot: Bool { CommandLine.arguments.contains("--snapshot") }

    static var isPreview: Bool {
        CommandLine.arguments.contains("--preview-window")
    }

    static var recordsMeasurements: Bool {
        allowsPersistentMeasurements(arguments: CommandLine.arguments)
    }

    static func allowsPersistentMeasurements(arguments: [String]) -> Bool {
        !arguments.contains("--preview-window") && !arguments.contains("--snapshot")
            && !arguments.contains(where: { $0.hasPrefix("--self-test-") })
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        if allowsPersistentMeasurements(arguments: ["Szlauch", "--preview-window"]) {
            failures.append("podgląd okna modyfikowałby historię transferu")
        }
        if !allowsPersistentMeasurements(arguments: ["Szlauch"]) {
            failures.append("zwykłe uruchomienie nie zapisywałoby pomiarów")
        }
        return failures
    }
}

private struct PulseTheme: Equatable {
    enum Variant: String, CaseIterable {
        case mech
        case zatoka
        case sliwka

        var label: String {
            switch self {
            case .mech: return "Mech"
            case .zatoka: return "Zatoka"
            case .sliwka: return "Śliwka"
            }
        }

        var foundation: Color {
            switch self {
            case .mech: return Color(hex: 0x111915)
            case .zatoka: return Color(hex: 0x03191D)
            case .sliwka: return Color(hex: 0x17141C)
            }
        }

        var surface: Color {
            switch self {
            case .mech: return Color(hex: 0x17231D)
            case .zatoka: return Color(hex: 0x073C42)
            case .sliwka: return Color(hex: 0x241D2C)
            }
        }

        var edge: Color {
            switch self {
            case .mech: return Color(hex: 0x345344)
            case .zatoka: return Color(hex: 0x39F5EF)
            case .sliwka: return Color(hex: 0x534263)
            }
        }

        var accent: Color {
            switch self {
            case .mech: return Color(hex: 0x33E982)
            case .zatoka: return Color(hex: 0x00F79C)
            case .sliwka: return Color(hex: 0xB59AF7)
            }
        }

        var download: Color {
            switch self {
            case .mech: return Color(hex: 0x5DC9F2)
            case .zatoka: return Color(hex: 0x28EEFF)
            case .sliwka: return Color(hex: 0x61D1C6)
            }
        }

        var upload: Color {
            switch self {
            case .mech: return Color(hex: 0xF09A72)
            case .zatoka: return Color(hex: 0xFFAF79)
            case .sliwka: return Color(hex: 0xF2A36E)
            }
        }

        var next: Variant {
            let variants = Self.allCases
            guard let index = variants.firstIndex(of: self) else { return .mech }
            return variants[(index + 1) % variants.count]
        }
    }

    static let storageKey = "appearance-v2.palette"
    static let intensityStorageKey = "appearance-v2.intensity"
    static let opacityStorageKey = "appearance-v2.opacity"
    static let defaultIntensity = 0.65
    static let minimumIntensity = 0.18
    static let maximumIntensity = 1.0
    static let defaultOpacity = 1.0
    static let minimumOpacity = 0.62
    static let maximumOpacity = 1.0
    static let mech = PulseTheme(variant: .mech)
    static let defaultTheme = PulseTheme(variant: .zatoka)

    let variant: Variant
    let intensity: Double

    init(variant: Variant, intensity: Double = defaultIntensity) {
        self.variant = variant
        self.intensity = Self.clampedIntensity(intensity)
    }

    init?(storedValue: String, intensity: Double = defaultIntensity) {
        guard let variant = Variant(rawValue: storedValue) else { return nil }
        self.init(variant: variant, intensity: intensity)
    }

    static var selected: PulseTheme {
        let intensity = storedIntensity()
        let saved = UserDefaults.standard.string(forKey: storageKey) ?? ""
        return PulseTheme(storedValue: saved, intensity: intensity) ?? defaultTheme.withIntensity(intensity)
    }

    static func storedIntensity() -> Double {
        clampedIntensity(storedDouble(forKey: intensityStorageKey, fallback: defaultIntensity))
    }

    static func clampedIntensity(_ intensity: Double) -> Double {
        min(max(intensity, minimumIntensity), maximumIntensity)
    }

    static func clampedOpacity(_ opacity: Double) -> Double {
        min(max(opacity, minimumOpacity), maximumOpacity)
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let sequence = mech.cycled().cycled().cycled()
        if sequence.variant != .mech {
            failures.append("cykl palet nie wraca do Mechu po trzech kliknięciach")
        }
        if PulseTheme(storedValue: "zatoka")?.variant != .zatoka {
            failures.append("nazwana paleta nie jest poprawnie odczytywana")
        }
        if PulseTheme(storedValue: "z1-strong|z2-light|z3-cta") != nil {
            failures.append("stary losowy format palety nie powinien być używany")
        }
        return failures
    }

    private static func storedDouble(forKey key: String, fallback: Double) -> Double {
        let stored = UserDefaults.standard.object(forKey: key)
        if let value = stored as? NSNumber {
            return value.doubleValue
        }
        if let value = stored as? String, let number = Double(value) {
            return number
        }
        return fallback
    }

    var storedValue: String {
        variant.rawValue
    }

    func withIntensity(_ intensity: Double) -> PulseTheme {
        PulseTheme(variant: variant, intensity: intensity)
    }

    func cycled() -> PulseTheme {
        PulseTheme(variant: variant.next, intensity: intensity)
    }

    private var semanticIntensity: Double { max(intensity, 0.92) }

    var foundation: Color { variant.foundation }
    var main: Color { variant.surface.opacity(intensity) }
    var light: Color { variant.edge.opacity(max(intensity, 0.52)) }
    var cta: Color { variant.accent.opacity(semanticIntensity) }
    var inbound: Color { variant.download.opacity(semanticIntensity) }
    var outbound: Color { variant.upload.opacity(semanticIntensity) }
}

private enum AppearanceDefaultsMigration {
    private static let completedKey = "migration-v2.full-opacity-dark-panel"

    static func run(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: completedKey) else { return }
        defaults.set(PulseTheme.defaultOpacity, forKey: PulseTheme.opacityStorageKey)
        defaults.set(true, forKey: completedKey)
    }

    static func selfTestFailures() -> [String] {
        let suiteName = "app.szlauch.macos.tests.appearance.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return ["nie udało się utworzyć izolowanych ustawień testowych"]
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(PulseTheme.minimumOpacity, forKey: PulseTheme.opacityStorageKey)
        run(defaults: defaults)
        if defaults.double(forKey: PulseTheme.opacityStorageKey) != PulseTheme.defaultOpacity {
            return ["pierwszy start nie przywraca pełnej opacity"]
        }

        defaults.set(0.78, forKey: PulseTheme.opacityStorageKey)
        run(defaults: defaults)
        if abs(defaults.double(forKey: PulseTheme.opacityStorageKey) - 0.78) > 0.001 {
            return ["kolejny start nadpisuje świadomie wybraną opacity"]
        }
        return []
    }
}

private enum Palette {
    static let background = Color.clear
    static var surface: Color { Color.white.opacity(0.035) }
    static var soft: Color { PulseTheme.selected.cta.opacity(0.15) }
    static let ink = Color(hex: 0xF8F5EF)
    static let muted = Color(hex: 0xC1B9C9)
    static var line: Color { Color.white.opacity(0.12) }
    static var strong: Color { PulseTheme.selected.cta }
    static var action: Color { PulseTheme.selected.cta }
    static var metric: Color { PulseTheme.selected.cta }
    static var inbound: Color { PulseTheme.selected.inbound }
    static var outbound: Color { PulseTheme.selected.outbound }
    static var warning: Color { Color(hex: 0xFFD06A).opacity(max(PulseTheme.selected.intensity, 0.78)) }
    static var danger: Color { Color(hex: 0xFF7B8F).opacity(max(PulseTheme.selected.intensity, 0.82)) }
}

private extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: opacity
        )
    }
}

private extension NSColor {
    convenience init(hex: UInt, alpha: CGFloat = 1) {
        self.init(
            calibratedRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: alpha
        )
    }
}

private final class WindowOpacityView: NSView {
    var opacity: Double = PulseTheme.defaultOpacity {
        didSet { applyOpacity() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyOpacity()
    }

    private func applyOpacity() {
        window?.alphaValue = CGFloat(PulseTheme.clampedOpacity(opacity))
    }
}

private struct WindowOpacityController: NSViewRepresentable {
    let opacity: Double

    func makeNSView(context: Context) -> WindowOpacityView {
        let view = WindowOpacityView(frame: .zero)
        view.opacity = opacity
        return view
    }

    func updateNSView(_ view: WindowOpacityView, context: Context) {
        view.opacity = opacity
    }
}

private struct PulseThemeKey: EnvironmentKey {
    static let defaultValue = PulseTheme.defaultTheme
}

private extension EnvironmentValues {
    var pulseTheme: PulseTheme {
        get { self[PulseThemeKey.self] }
        set { self[PulseThemeKey.self] = newValue }
    }
}

private enum GlassTone {
    case light
    case main

    func tint(for theme: PulseTheme) -> Color {
        switch self {
        case .light:
            return theme.main.opacity(0.18)
        case .main:
            return theme.main.opacity(0.34)
        }
    }

    func backdrop(for theme: PulseTheme) -> LinearGradient {
        switch self {
        case .light:
            return LinearGradient(
                colors: [
                    theme.main.opacity(0.20),
                    theme.light.opacity(0.055),
                    theme.cta.opacity(0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .main:
            return LinearGradient(
                colors: [
                    theme.main.opacity(0.40),
                    theme.main.opacity(0.25),
                    theme.cta.opacity(0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    func edge(for theme: PulseTheme) -> Color {
        switch self {
        case .light:
            return theme.light.opacity(0.10)
        case .main:
            return theme.light.opacity(0.12)
        }
    }
}

private struct GlassSurface: ViewModifier {
    @Environment(\.pulseTheme) private var theme
    let radius: CGFloat
    let tone: GlassTone
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if RuntimeMode.isSnapshot {
            content.background(tone.backdrop(for: theme), in: RoundedRectangle(cornerRadius: radius))
        } else if #available(macOS 26.0, *) {
            content
                .background(
                    tone.backdrop(for: theme),
                    in: RoundedRectangle(cornerRadius: radius, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(tone.edge(for: theme), lineWidth: 0.7)
                }
                .glassEffect(
                    Glass.regular.tint(tone.tint(for: theme)).interactive(interactive),
                    in: RoundedRectangle(cornerRadius: radius, style: .continuous)
                )
        } else {
            content
                .background(tone.backdrop(for: theme), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(tone.edge(for: theme), lineWidth: 0.7)
                }
        }
    }
}

private struct InstrumentSurface: ViewModifier {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let radius: CGFloat

    private var backdrop: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(theme.foundation.opacity(reduceTransparency || RuntimeMode.isSnapshot ? 1 : 0.84))

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            theme.main.opacity(0.50),
                            theme.foundation.opacity(0.42),
                            theme.main.opacity(0.27)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RadialGradient(
                colors: [theme.inbound.opacity(0.18 * theme.intensity), .clear],
                center: .top,
                startRadius: 3,
                endRadius: 165
            )

            RadialGradient(
                colors: [theme.cta.opacity(0.14 * theme.intensity), .clear],
                center: .bottomTrailing,
                startRadius: 3,
                endRadius: 158
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency || RuntimeMode.isSnapshot {
            content.background(backdrop)
        } else if #available(macOS 26.0, *) {
            content
                .background(backdrop)
                .glassEffect(
                    Glass.regular.tint(theme.main.opacity(0.17)),
                    in: RoundedRectangle(cornerRadius: radius, style: .continuous)
                )
        } else {
            content
                .background(backdrop)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

private extension View {
    @ViewBuilder
    func snapshotFallback<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        if RuntimeMode.isSnapshot && !CommandLine.arguments.contains("--native-controls") {
            label()
        } else {
            self
        }
    }

    func pulseGlass(
        radius: CGFloat = 14,
        tone: GlassTone = .light,
        interactive: Bool = false
    ) -> some View {
        modifier(GlassSurface(radius: radius, tone: tone, interactive: interactive))
    }

    func instrumentGlass(radius: CGFloat = 18) -> some View {
        modifier(InstrumentSurface(radius: radius))
    }
}

private struct PanelBackdrop: View {
    let theme: PulseTheme

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThickMaterial)

            Rectangle()
                .fill(theme.foundation.opacity(0.50))

            LinearGradient(
                colors: [
                    theme.main.opacity(0.60),
                    theme.main.opacity(0.33),
                    theme.main.opacity(0.48)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [theme.cta.opacity(0.12), .clear],
                center: .topLeading,
                startRadius: 6,
                endRadius: 240
            )

            RadialGradient(
                colors: [theme.light.opacity(0.10), .clear],
                center: .bottomTrailing,
                startRadius: 18,
                endRadius: 260
            )
        }
    }
}

private struct LinkCounter {
    let incomingBytes: UInt64
    let outgoingBytes: UInt64
    var interfaceIndex: UInt32 = 0
}

private struct InterfaceCounter {
    let name: String
    let displayName: String
    let address: String
    let monitoredCounters: [String: LinkCounter]
    let timestamp: Date
}

private struct NetworkState {
    let interfaceName: String
    let monitoredInterfaces: [String]
    let displayName: String
    let address: String
    let instantUpload: Double
    let instantDownload: Double
    let recentRates: [TrafficChartSample]
    let isConnected: Bool

    static let initial = NetworkState(
        interfaceName: "—",
        monitoredInterfaces: [],
        displayName: "Sprawdzam sieć",
        address: "—",
        instantUpload: 0,
        instantDownload: 0,
        recentRates: [],
        isConnected: false
    )
}

private struct WiFiState {
    enum Connection {
        case loading
        case unavailable
        case poweredOff
        case disconnected
        case connected
    }

    let connection: Connection
    let interfaceName: String?
    let networkName: String?
    let rssi: Int?

    static let initial = WiFiState(connection: .loading, interfaceName: nil, networkName: nil, rssi: nil)

    var symbolName: String {
        switch connection {
        case .connected where (rssi ?? 0) <= -75:
            return "wifi.exclamationmark"
        case .connected:
            return "wifi"
        case .loading, .unavailable, .poweredOff, .disconnected:
            return "wifi.slash"
        }
    }

    var isWeak: Bool {
        connection == .connected && (rssi ?? 0) <= -75
    }

    var toolTip: String {
        switch connection {
        case .loading:
            return "Wi-Fi: sprawdzam"
        case .unavailable:
            return "Wi-Fi: niedostępne"
        case .poweredOff:
            return "Wi-Fi: wyłączone"
        case .disconnected:
            return "Wi-Fi: brak połączenia"
        case .connected:
            let name = networkName.map { " · \($0)" } ?? ""
            let signal = rssi.map { " · \($0) dBm" } ?? ""
            return "Wi-Fi: połączono\(name)\(signal)"
        }
    }
}

private enum WiFiIdentity {
    static func matches(_ lhs: String?, _ rhs: String?) -> Bool {
        guard let lhs = normalized(lhs), let rhs = normalized(rhs) else {
            return false
        }
        return lhs == rhs
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        if !matches("Domowa_5G", "Domowa_5G") {
            failures.append("identyczna nazwa aktywnej sieci nie została rozpoznana")
        }
        if !matches("Cafe\u{301}", "Café") {
            failures.append("kanonicznie równoważne nazwy Wi-Fi powinny być rozpoznane")
        }
        if matches("Biuro", "biuro") {
            failures.append("nazwy SSID pozostają rozróżniane wielkością liter")
        }
        if matches(nil, "Biuro") || matches("", "Biuro") {
            failures.append("brak nazwy nie może oznaczać aktywnej sieci")
        }
        return failures
    }

    private static func normalized(_ name: String?) -> String? {
        guard let name, !name.isEmpty else { return nil }
        return name.precomposedStringWithCanonicalMapping
    }
}

private enum WiFiSettingsDestination {
    static let destinations = [
        "x-apple.systempreferences:com.apple.wifi-settings-extension",
        "x-apple.systempreferences:com.apple.Network-Settings.extension",
        "x-apple.systempreferences:com.apple.preference.network"
    ]

    static func open() {
        for destination in destinations {
            guard let url = URL(string: destination) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    static func selfTestFailures() -> [String] {
        guard destinations.first == "x-apple.systempreferences:com.apple.wifi-settings-extension" else {
            return ["skrót nie prowadzi najpierw do panelu Wi-Fi macOS"]
        }
        if destinations.contains("x-apple.systempreferences:com.apple.WiFi-Settings.extension") {
            return ["lista nadal zawiera nieaktualny identyfikator panelu Wi-Fi"]
        }
        return []
    }
}

private struct CPUCounter {
    let active: UInt64
    let total: UInt64

    func usage(since previous: CPUCounter) -> Double? {
        guard total > previous.total, active >= previous.active else { return nil }
        let delta = active - previous.active
        let elapsed = total - previous.total
        guard delta <= elapsed else { return nil }
        return Double(delta) / Double(elapsed)
    }
}

private enum ProcessSort: String, CaseIterable {
    case cpu = "CPU"
    case memory = "RAM"
}

private struct ProcessUsage: Identifiable {
    let id: String
    let name: String
    let cpu: Double
    let memoryBytes: UInt64
}

private struct SystemState {
    let cpuUsage: Double
    let memoryUsed: UInt64
    let memoryTotal: UInt64
    let coreUsages: [Double]
    let cpuProcesses: [ProcessUsage]
    let memoryProcesses: [ProcessUsage]

    static let initial = SystemState(
        cpuUsage: 0,
        memoryUsed: 0,
        memoryTotal: ProcessInfo.processInfo.physicalMemory,
        coreUsages: [],
        cpuProcesses: [],
        memoryProcesses: []
    )
}

private struct WiFiNetworkOption: Identifiable {
    let id: String
    let name: String
    let signal: Int
    let secured: Bool
    let network: CWNetwork

    var signalSymbol: String {
        signal <= -78 ? "wifi.exclamationmark" : "wifi"
    }
}

private struct WiFiScanResult {
    let networks: [WiFiNetworkOption]
    let namesAreRestricted: Bool
}

private enum PersonalHotspotStore {
    private static let nameKey = "wifi-v1.personal-hotspot.name"

    static func current() -> String? {
        normalizedName(UserDefaults.standard.string(forKey: nameKey) ?? "")
    }

    static func set(_ name: String?) {
        if let name = normalizedName(name ?? "") {
            UserDefaults.standard.set(name, forKey: nameKey)
        } else {
            UserDefaults.standard.removeObject(forKey: nameKey)
        }
    }

    static func normalizedName(_ name: String) -> String? {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }

    static func suggestion(wifi: WiFiState, primary: String, cost: ConnectionCost) -> String? {
        guard cost.isMetered, wifi.connection == .connected, wifi.interfaceName == primary,
              let name = wifi.networkName else { return nil }
        return normalizedName(name)
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let wifi = WiFiState(connection: .connected, interfaceName: "en0", networkName: "Phone", rssi: nil)
        if suggestion(wifi: wifi, primary: "en0", cost: .metered) != "Phone" ||
            suggestion(wifi: wifi, primary: "en1", cost: .metered) != nil ||
            suggestion(wifi: wifi, primary: "en0", cost: .standard) != nil {
            failures.append("niepoprawna podpowiedź dla hotspotu")
        }
        if normalizedName("  Mój iPhone \n") != "Mój iPhone" {
            failures.append("nazwa hotspotu nie usuwa zbędnych odstępów")
        }
        if normalizedName(" \n\t ") != nil {
            failures.append("pusta nazwa hotspotu powinna usuwać wybór")
        }
        return failures
    }
}

private enum ConnectionCost {
    case loading
    case metered
    case standard
    case offline

    var isMetered: Bool {
        self == .metered
    }

    var label: String {
        switch self {
        case .loading: return "Sprawdzam połączenie"
        case .metered: return "Aktywny teraz"
        case .standard: return "Teraz poza hotspotem"
        case .offline: return "Brak połączenia"
        }
    }
}

private enum TrafficRoute: String, Codable, Hashable {
    case wifi
    case hotspot
    case other
}

private struct TrafficTotals {
    var download: UInt64 = 0
    var upload: UInt64 = 0

    var total: UInt64 {
        download + upload
    }

    mutating func add(download: UInt64, upload: UInt64) {
        self.download += download
        self.upload += upload
    }
}

private struct TrafficBucket: Codable, Identifiable, Equatable {
    let minute: Date
    var wifiDownload: UInt64 = 0
    var wifiUpload: UInt64 = 0
    var hotspotDownload: UInt64 = 0
    var hotspotUpload: UInt64 = 0
    var otherDownload: UInt64 = 0
    var otherUpload: UInt64 = 0
    var isAggregate: Bool? = nil

    var id: Date { minute }

    var totalDownload: UInt64 {
        wifiDownload + hotspotDownload + otherDownload
    }

    var totalUpload: UInt64 {
        wifiUpload + hotspotUpload + otherUpload
    }

    mutating func add(download: UInt64, upload: UInt64, route: TrafficRoute) {
        switch route {
        case .wifi:
            wifiDownload += download
            wifiUpload += upload
        case .hotspot:
            hotspotDownload += download
            hotspotUpload += upload
        case .other:
            otherDownload += download
            otherUpload += upload
        }
    }

    func totals(for route: TrafficRoute?) -> TrafficTotals {
        switch route {
        case .wifi:
            return TrafficTotals(download: wifiDownload, upload: wifiUpload)
        case .hotspot:
            return TrafficTotals(download: hotspotDownload, upload: hotspotUpload)
        case .other:
            return TrafficTotals(download: otherDownload, upload: otherUpload)
        case nil:
            return TrafficTotals(download: totalDownload, upload: totalUpload)
        }
    }
}

private struct HotspotReset: Codable {
    let day: Date
    let download: UInt64
    let upload: UInt64
}

private struct TrafficHistoryState {
    let buckets: [TrafficBucket]
    var hotspotReset: HotspotReset? = nil

    static let initial = TrafficHistoryState(buckets: [])

    func totals(
        for route: TrafficRoute? = nil,
        from start: Date? = nil,
        through end: Date? = nil
    ) -> TrafficTotals {
        buckets.reduce(into: TrafficTotals()) { result, bucket in
            if let start, bucket.minute < start { return }
            if let end, bucket.minute > end { return }
            let values = bucket.totals(for: route)
            result.add(download: values.download, upload: values.upload)
        }
    }

    func todayTotals(for route: TrafficRoute? = nil, now: Date = Date(), calendar: Calendar = .current) -> TrafficTotals {
        totals(for: route, from: calendar.startOfDay(for: now), through: now)
    }

    func hotspotDays(count: Int = 7, now: Date = Date(), calendar: Calendar = .current) -> [HotspotDayUsage] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) else {
                return nil
            }
            var values = totals(for: .hotspot, from: day, through: tomorrow.addingTimeInterval(-0.001))
            if let reset = hotspotReset {
                if day < reset.day {
                    values = TrafficTotals()
                } else if day == reset.day {
                    values = TrafficTotals(
                        download: values.download >= reset.download ? values.download - reset.download : 0,
                        upload: values.upload >= reset.upload ? values.upload - reset.upload : 0
                    )
                }
            }
            return HotspotDayUsage(day: day, totals: values)
        }
    }
}

private struct HotspotDayUsage: Identifiable {
    let day: Date
    let totals: TrafficTotals

    var id: Date { day }
}

private struct TrafficRateSample: Codable, Identifiable {
    static let interval: TimeInterval = 5

    let timestamp: Date
    let download: Double
    let upload: Double

    var id: Date { timestamp }
}

private struct TrafficRateHistoryState {
    let samples: [TrafficRateSample]

    static let initial = TrafficRateHistoryState(samples: [])
}

private enum TrafficRange: String, CaseIterable, Identifiable {
    case quarterHour = "15 MIN"
    case hour = "1 H"
    case today = "DZIŚ"

    var id: String { rawValue }

    var bucketDuration: TimeInterval {
        switch self {
        case .quarterHour, .hour: return 60
        case .today: return 15 * 60
        }
    }

    func start(at date: Date) -> Date {
        switch self {
        case .quarterHour:
            return date.addingTimeInterval(-15 * 60)
        case .hour:
            return date.addingTimeInterval(-60 * 60)
        case .today:
            return Calendar.current.startOfDay(for: date)
        }
    }

    func plotCount(at date: Date) -> Int {
        switch self {
        case .quarterHour: return 15
        case .hour: return 60
        case .today:
            let elapsed = date.timeIntervalSince(start(at: date))
            return Int(elapsed / bucketDuration) + 1
        }
    }
}

private struct TrafficChartSample: Identifiable {
    static let liveDuration: TimeInterval = 30
    static let liveGap: TimeInterval = 2.5

    let timestamp: Date
    let download: Double
    let upload: Double
    var intervalEnd: Date? = nil

    var id: Date { timestamp }

    static func liveSamples(
        after previous: [TrafficChartSample], intermediate: [TrafficChartSample],
        at timestamp: Date, download: Double, upload: Double
    ) -> [TrafficChartSample] {
        let start = timestamp.addingTimeInterval(-liveDuration)
        var samples = previous.filter { $0.timestamp >= start && $0.timestamp < timestamp }
        for sample in intermediate where sample.timestamp >= start && sample.timestamp < timestamp {
            if sample.timestamp > (samples.last?.timestamp ?? .distantPast) { samples.append(sample) }
        }
        samples.append(TrafficChartSample(timestamp: timestamp, download: download, upload: upload))
        return samples
    }

    // Each intermediate point is a rolling one-second rate, never an accounting delta.
    static func rate(from prior: InterfaceCounter, to next: InterfaceCounter) -> TrafficChartSample? {
        let duration = next.timestamp.timeIntervalSince(prior.timestamp)
        guard (0.75...1.25).contains(duration),
              next.monitoredCounters.count == prior.monitoredCounters.count,
              !next.monitoredCounters.isEmpty else { return nil }
        var download = 0.0
        var upload = 0.0
        for (name, value) in next.monitoredCounters {
            guard let old = prior.monitoredCounters[name], value.interfaceIndex == old.interfaceIndex,
                  value.incomingBytes >= old.incomingBytes, value.outgoingBytes >= old.outgoingBytes else { return nil }
            download += Double(value.incomingBytes - old.incomingBytes)
            upload += Double(value.outgoingBytes - old.outgoingBytes)
        }
        return TrafficChartSample(timestamp: next.timestamp, download: download / duration, upload: upload / duration)
    }
}

private struct TrafficWindow {
    let chartSamples: [TrafficChartSample]
    let start: Date
    let end: Date
    let totals: TrafficTotals
    let hasPartialMinute: Bool
    let maximumDownload: Double
    let maximumUpload: Double
    let averageDownload: Double
    let averageUpload: Double

    static func make(
        from history: TrafficHistoryState,
        rateHistory: TrafficRateHistoryState,
        range: TrafficRange,
        now: Date = Date()
    ) -> TrafficWindow {
        let start = range.start(at: now)
        let minuteStart = Calendar.current.dateInterval(of: .minute, for: start)?.start ?? start
        let matching = history.buckets.filter { $0.minute >= minuteStart && $0.minute <= now }
        var totals = TrafficTotals()
        var hasPartialMinute = false

        for bucket in matching {
            if bucket.minute < start {
                // Only minute totals are stored. Estimate the overlap and label it in the UI.
                let fraction = 1 - start.timeIntervalSince(bucket.minute) / 60
                totals.add(
                    download: UInt64((Double(bucket.totalDownload) * fraction).rounded()),
                    upload: UInt64((Double(bucket.totalUpload) * fraction).rounded())
                )
                hasPartialMinute = true
            } else {
                totals.add(download: bucket.totalDownload, upload: bucket.totalUpload)
            }
        }

        let chartSamples: [TrafficChartSample]
        if range == .today {
            let count = range.plotCount(at: now)
            var downloads = Array(repeating: 0.0, count: count)
            var uploads = Array(repeating: 0.0, count: count)
            // Only explicitly marked day aggregates lack minute-level timing.
            for bucket in matching where bucket.isAggregate != true {
                let offset = max(0, bucket.minute.timeIntervalSince(start))
                let index = min(count - 1, Int(offset / range.bucketDuration))
                downloads[index] += Double(bucket.totalDownload)
                uploads[index] += Double(bucket.totalUpload)
            }
            chartSamples = (0..<count).map { index in
                let from = start.addingTimeInterval(Double(index) * range.bucketDuration)
                let through = min(now, from.addingTimeInterval(range.bucketDuration))
                let elapsed = max(through.timeIntervalSince(from), 1)
                return TrafficChartSample(
                    timestamp: from,
                    download: downloads[index] / elapsed,
                    upload: uploads[index] / elapsed,
                    intervalEnd: through
                )
            }
        } else {
            chartSamples = rateHistory.samples
                .filter { $0.timestamp >= start && $0.timestamp <= now }
                .map {
                    TrafficChartSample(
                        timestamp: $0.timestamp,
                        download: $0.download,
                        upload: $0.upload
                    )
                }
        }

        let averageDownload: Double
        let averageUpload: Double
        if range == .today {
            let elapsed = max(now.timeIntervalSince(start), 1)
            averageDownload = Double(totals.download) / elapsed
            averageUpload = Double(totals.upload) / elapsed
        } else {
            let sampleCount = max(Double(chartSamples.count), 1)
            averageDownload = chartSamples.map(\.download).reduce(0, +) / sampleCount
            averageUpload = chartSamples.map(\.upload).reduce(0, +) / sampleCount
        }
        return TrafficWindow(
            chartSamples: chartSamples,
            start: start,
            end: now,
            totals: totals,
            hasPartialMinute: hasPartialMinute,
            maximumDownload: chartSamples.map(\.download).max() ?? 0,
            maximumUpload: chartSamples.map(\.upload).max() ?? 0,
            averageDownload: averageDownload,
            averageUpload: averageUpload
        )
    }
}

private struct ForecastHour: Identifiable {
    let id = UUID()
    let time: String
    let date: Date?
    let temperature: Double
    let precipitationProbability: Int?
    let precipitation: Double?
    let windSpeed: Double
    let windGusts: Double?
    let weatherCode: Int
    var precipitationStart: Date? = nil
    var isDay: Bool = true

    var rainStart: Date? { precipitationStart ?? date }
    var rainEnd: Date? { rainStart?.addingTimeInterval(3600) }

    var shortTime: String {
        String(time.suffix(5))
    }
}

private struct RainNotice {
    let compactText: String
    let detailText: String
}

private struct AirQualitySnapshot {
    let europeanAQI: Int?
    let pm25: Double?
    let pm10: Double?
    let uvIndex: Double?

    var qualityLabel: String {
        guard let europeanAQI else { return "brak danych" }
        switch europeanAQI {
        case ...20: return "dobre"
        case 21...40: return "OK"
        case 41...60: return "średnie"
        case 61...80: return "słabe"
        case 81...100: return "złe"
        default: return "bardzo złe"
        }
    }

    var detailText: String {
        var parts: [String] = []
        if let europeanAQI {
            parts.append("AQI \(europeanAQI)")
        }
        if let pm25 {
            parts.append("PM2.5 \(WeatherDisplay.micrograms(pm25))")
        }
        return parts.isEmpty ? "Open-Meteo AQI" : parts.joined(separator: " · ")
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let sample = AirQualitySnapshot(
            europeanAQI: 26,
            pm25: 8.7,
            pm10: 11.4,
            uvIndex: 0
        )
        if sample.qualityLabel != "OK" {
            failures.append("AQI 26 powinien być opisany jako OK")
        }
        if !sample.detailText.contains("PM2.5 8,7 µg/m³") {
            failures.append("PM2.5 powinno mieć polski przecinek i jednostkę")
        }
        let poor = AirQualitySnapshot(
            europeanAQI: 82,
            pm25: nil,
            pm10: nil,
            uvIndex: nil
        )
        if poor.qualityLabel != "złe" {
            failures.append("AQI 82 powinien być opisany jako złe")
        }
        return failures
    }
}

private struct WeatherPlace {
    let name: String
    let latitude: Double
    let longitude: Double
    let usesDeviceLocation: Bool
}

private enum WeatherSource: String {
    case openMeteo
    case icon
    case metNo

    var label: String {
        switch self {
        case .openMeteo: return "Open-Meteo AUTO"
        case .icon: return "DWD ICON"
        case .metNo: return "MET Norway"
        }
    }

    var shortLabel: String {
        switch self {
        case .openMeteo: return "AUTO"
        case .icon: return "ICON"
        case .metNo: return "MET.no"
        }
    }
}

private enum ForecastRange: String, CaseIterable, Identifiable {
    case fourHours = "4 H"
    case twelveHours = "12 H"
    case day = "24 H"

    var id: String { rawValue }

    var hourCount: Int {
        switch self {
        case .fourHours: return 4
        case .twelveHours: return 12
        case .day: return 24
        }
    }

    var sampleStride: Int {
        switch self {
        case .fourHours: return 1
        case .twelveHours: return 3
        case .day: return 6
        }
    }
}

private enum WeatherMode {
    case loading
    case needsLocation
    case ready
    case notFound
    case failure
}

private struct WeatherState {
    let mode: WeatherMode
    let place: WeatherPlace?
    let temperature: Double?
    let apparentTemperature: Double?
    let weatherCode: Int?
    let windSpeed: Double?
    let windGusts: Double?
    let precipitation: Double?
    let hours: [ForecastHour]
    let outlook: String
    let source: WeatherSource
    var fallbackFrom: WeatherSource? = nil
    var fetchedAt: Date? = nil
    var isDay: Bool = true
    var refreshFailed: Bool = false

    func isStale(now: Date = Date()) -> Bool {
        guard mode == .ready else { return false }
        return refreshFailed || now.timeIntervalSince(fetchedAt ?? .distantPast) > 1800
            || (hours.last?.date.map { $0 < now } ?? true)
    }

    static func loading(source: WeatherSource, place: WeatherPlace? = nil) -> WeatherState {
        WeatherState(
            mode: .loading,
            place: place,
            temperature: nil,
            apparentTemperature: nil,
            weatherCode: nil,
            windSpeed: nil,
            windGusts: nil,
            precipitation: nil,
            hours: [],
            outlook: "Pobieram prognozę",
            source: source
        )
    }

    static let needsLocation = WeatherState(
        mode: .needsLocation,
        place: nil,
        temperature: nil,
        apparentTemperature: nil,
        weatherCode: nil,
        windSpeed: nil,
        windGusts: nil,
        precipitation: nil,
        hours: [],
        outlook: "Włącz lokalizację lub wpisz miejscowość",
        source: .openMeteo
    )

    static func locationFailure(source: WeatherSource) -> WeatherState {
        WeatherState(
            mode: .needsLocation,
            place: nil,
            temperature: nil,
            apparentTemperature: nil,
            weatherCode: nil,
            windSpeed: nil,
            windGusts: nil,
            precipitation: nil,
            hours: [],
            outlook: "Nie dostałem lokalizacji. Wpisz miejscowość lub sprawdź zgodę.",
            source: source
        )
    }

    func resolvingDeviceName(_ updatedPlace: WeatherPlace?) -> WeatherState {
        guard let place, let updatedPlace, place.usesDeviceLocation, updatedPlace.usesDeviceLocation,
              place.latitude == updatedPlace.latitude, place.longitude == updatedPlace.longitude else { return self }
        return WeatherState(
            mode: mode,
            place: updatedPlace,
            temperature: temperature,
            apparentTemperature: apparentTemperature,
            weatherCode: weatherCode,
            windSpeed: windSpeed,
            windGusts: windGusts,
            precipitation: precipitation,
            hours: hours,
            outlook: outlook,
            source: source,
            fallbackFrom: fallbackFrom,
            fetchedAt: fetchedAt,
            isDay: isDay,
            refreshFailed: refreshFailed
        )
    }
}

private enum SleepMode {
    case loading
    case enabled
    case disabled
    case unknown
    case failure

    var isPreventingSleep: Bool {
        self == .enabled
    }

    var label: String {
        switch self {
        case .loading: return "Sprawdzam stan"
        case .enabled: return "Aktywne"
        case .disabled: return "Wyłączone"
        case .unknown: return "Stan nieznany"
        case .failure: return "Brak odczytu"
        }
    }
}

private struct SleepState {
    let mode: SleepMode
    let configured: Bool

    static let loading = SleepState(mode: .loading, configured: false)
}

private enum VPNMode {
    case loading
    case connected
    case connecting
    case disconnected
    case disconnecting
    case selectionRequired
    case unavailable
    case failure

    var isActive: Bool {
        self == .connected || self == .connecting
    }

    var isToggleable: Bool {
        self != .loading && self != .selectionRequired && self != .unavailable && self != .failure
    }

    var label: String {
        switch self {
        case .loading: return "Sprawdzam stan"
        case .connected: return "Połączony"
        case .connecting: return "Łączenie"
        case .disconnected: return "Rozłączony"
        case .disconnecting: return "Rozłączanie"
        case .selectionRequired: return "Połącz raz w WireGuard"
        case .unavailable: return "Brak tunelu"
        case .failure: return "Brak odczytu"
        }
    }
}

private struct VPNState {
    let mode: VPNMode
    let serviceID: String?
    let serviceName: String?

    static let loading = VPNState(mode: .loading, serviceID: nil, serviceName: nil)

    var title: String {
        "VPN lokalny"
    }

    var subtitle: String {
        guard let serviceName else { return mode.label }
        return "\(mode.label) · \(serviceName)"
    }
}

private struct MessageBanner {
    enum Kind {
        case success
        case error
    }

    let kind: Kind
    let text: String
}

private struct CommandOutput {
    let stdout: String
    let stderr: String
    let exitCode: Int32
}

private enum ActionResult {
    case success
    case cancelled
    case failure(String)
}

private enum CommandRunner {
    static func run(_ executable: String, _ arguments: [String], timeout: TimeInterval = 12) -> CommandOutput {
        let process = Process()
        let output = Pipe()
        let errors = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = errors

        do {
            try process.run()
        } catch {
            return CommandOutput(stdout: "", stderr: error.localizedDescription, exitCode: -1)
        }
        output.fileHandleForWriting.closeFile()
        errors.fileHandleForWriting.closeFile()
        defer {
            output.fileHandleForReading.closeFile()
            errors.fileHandleForReading.closeFile()
        }
        let descriptors = [output.fileHandleForReading.fileDescriptor, errors.fileHandleForReading.fileDescriptor]
        for descriptor in descriptors { _ = fcntl(descriptor, F_SETFL, O_NONBLOCK) }
        var captured = [Data(), Data()]
        var finished = [false, false]
        var buffer = [UInt8](repeating: 0, count: 16_384)
        let deadline = ProcessInfo.processInfo.systemUptime + max(timeout, 0.01)
        var exitedAt: TimeInterval?
        var timedOut = false

        // Drain both pipes while the child runs; neither can fill and block waitUntilExit.
        while true {
            for index in 0..<2 where !finished[index] {
                for _ in 0..<16 {
                    let count = Darwin.read(descriptors[index], &buffer, buffer.count)
                    if count > 0 {
                        let remaining = max(0, 8 * 1024 * 1024 - captured[index].count)
                        captured[index].append(contentsOf: buffer.prefix(min(count, remaining)))
                    } else {
                        if count == 0 || (errno != EAGAIN && errno != EINTR) { finished[index] = true }
                        break
                    }
                }
            }
            let now = ProcessInfo.processInfo.systemUptime
            if !process.isRunning {
                if finished.allSatisfy({ $0 }) { break }
                if exitedAt == nil { exitedAt = now }
                // A descendant may inherit stdout; it must not hold the app's worker forever.
                if now - (exitedAt ?? now) >= 0.25 { break }
            } else if now >= deadline {
                timedOut = true
                process.terminate()
                let grace = now + 0.25
                while process.isRunning && ProcessInfo.processInfo.systemUptime < grace { usleep(10_000) }
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                let killedDeadline = ProcessInfo.processInfo.systemUptime + 0.5
                while process.isRunning && ProcessInfo.processInfo.systemUptime < killedDeadline { usleep(10_000) }
                break
            }
            var events = descriptors.enumerated().map { index, descriptor in
                pollfd(fd: finished[index] ? -1 : descriptor, events: Int16(POLLIN | POLLHUP), revents: 0)
            }
            _ = poll(&events, nfds_t(events.count), 20)
        }
        return CommandOutput(
            stdout: String(decoding: captured[0], as: UTF8.self),
            stderr: timedOut ? "Przekroczono czas oczekiwania." : String(decoding: captured[1], as: UTF8.self),
            exitCode: timedOut ? -2 : process.isRunning ? -1 : process.terminationStatus
        )
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let bulk = run("/bin/sh", ["-c", "printf '%98304s' x; printf '%98304s' y >&2"], timeout: 3)
        if bulk.exitCode != 0 || bulk.stdout.utf8.count != 98_304 || bulk.stderr.utf8.count != 98_304 {
            failures.append("duże stdout/stderr blokują polecenie lub tracą dane")
        }
        let started = ProcessInfo.processInfo.systemUptime
        let timed = run("/bin/sleep", ["2"], timeout: 0.05)
        if timed.exitCode != -2 || ProcessInfo.processInfo.systemUptime - started > 1.5 {
            failures.append("przekroczenie czasu nie zatrzymało polecenia")
        }
        let missing = run("/nonexistent/szlauch-test", [])
        if missing.exitCode != -1 { failures.append("brak polecenia nie zwraca błędu") }
        return failures
    }
}

private enum NetworkProbe {
    static func capture(reusing previous: InterfaceCounter? = nil, refreshMetadata: Bool = false) -> InterfaceCounter? {
        let monitoredCounters = externalCounters()
        guard !monitoredCounters.isEmpty,
              let interfaceName = preferredInterfaceName(in: monitoredCounters) else {
            return nil
        }
        let interfaceDisplayName: String
        let address: String
        if !refreshMetadata, let previous, previous.name == interfaceName {
            interfaceDisplayName = previous.displayName
            address = previous.address
        } else {
            interfaceDisplayName = displayName(for: interfaceName)
            address = ipv4Address(for: interfaceName) ?? "Brak adresu IPv4"
        }
        return InterfaceCounter(
            name: interfaceName,
            displayName: interfaceDisplayName,
            address: address,
            monitoredCounters: monitoredCounters,
            timestamp: Date()
        )
    }

    private static func preferredInterfaceName(in counters: [String: LinkCounter]) -> String? {
        if let primary = primaryInterfaceName(), counters[primary] != nil {
            return primary
        }
        return counters.keys.sorted().first
    }

    private static func primaryInterfaceName() -> String? {
        guard let store = SCDynamicStoreCreate(nil, "Szlauch" as CFString, nil, nil),
              let state = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString)
                as? [String: Any],
              let name = state["PrimaryInterface"] as? String else {
            return nil
        }
        return name
    }

    private static func externalCounters() -> [String: LinkCounter] {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return [:] }
        defer { freeifaddrs(pointer) }
        var networkInterfaces = Set<String>()
        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let entryPointer = current {
            let entry = entryPointer.pointee
            let name = String(cString: entry.ifa_name)
            if isExternalDataInterface(name), let address = entry.ifa_addr {
                let family = Int32(address.pointee.sa_family)
                if family == AF_INET || family == AF_INET6 { networkInterfaces.insert(name) }
            }
            current = entry.ifa_next
        }

        return linkCounters().filter { networkInterfaces.contains($0.key) }
    }

    static func captureTrace(reusing prior: InterfaceCounter) -> InterfaceCounter? {
        let counters = linkCounters().filter { prior.monitoredCounters[$0.key]?.interfaceIndex == $0.value.interfaceIndex }
        guard counters.count == prior.monitoredCounters.count else { return nil }
        return InterfaceCounter(name: prior.name, displayName: prior.displayName, address: prior.address,
                                monitoredCounters: counters, timestamp: Date())
    }

    private static func linkCounters() -> [String: LinkCounter] {
        // NET_RT_IFLIST2 provides if_data64. getifaddrs' if_data counters wrap at 4 GiB.
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, AF_UNSPEC, NET_RT_IFLIST2, 0]
        for _ in 0..<3 {
            var count = 0
            guard sysctl(&mib, u_int(mib.count), nil, &count, nil, 0) == 0, count > 0 else { return [:] }
            var data = Data(count: count)
            let result = data.withUnsafeMutableBytes { bytes in
                sysctl(&mib, u_int(mib.count), bytes.baseAddress, &count, nil, 0)
            }
            if result == 0 {
                data.count = count
                return parseLinkCounters(data)
            }
            if errno != ENOMEM { return [:] }
        }
        return [:]
    }

    private static func parseLinkCounters(_ data: Data) -> [String: LinkCounter] {
        var counters: [String: LinkCounter] = [:]
        data.withUnsafeBytes { bytes in
            var offset = 0
            while offset + 4 <= bytes.count {
                let length = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard length >= 4, offset + length <= bytes.count else { break }
                let type = bytes[offset + 3]
                if type == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size {
                    let message = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    if if_indextoname(UInt32(message.ifm_index), &name) != nil {
                        counters[String(cString: name)] = LinkCounter(
                            incomingBytes: message.ifm_data.ifi_ibytes,
                            outgoingBytes: message.ifm_data.ifi_obytes,
                            interfaceIndex: UInt32(message.ifm_index)
                        )
                    }
                }
                offset += length
            }
        }
        return counters
    }

    private static func isExternalDataInterface(_ name: String) -> Bool {
        if name.hasPrefix("pdp_ip") {
            return true
        }
        return name.range(of: #"^en[0-9]+$"#, options: .regularExpression) != nil
    }

    private static func ipv4Address(for interfaceName: String) -> String? {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else {
            return nil
        }
        defer { freeifaddrs(pointer) }

        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let entryPointer = current {
            let entry = entryPointer.pointee
            if String(cString: entry.ifa_name) == interfaceName,
               let address = entry.ifa_addr,
               Int32(address.pointee.sa_family) == AF_INET {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(
                    address,
                    socklen_t(address.pointee.sa_len),
                    &host,
                    socklen_t(host.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                ) == 0 {
                    return String(cString: host)
                }
            }
            current = entry.ifa_next
        }
        return nil
    }

    private static func displayName(for interfaceName: String) -> String {
        guard let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] else {
            return interfaceName
        }
        for item in interfaces {
            if SCNetworkInterfaceGetBSDName(item) as String? == interfaceName {
                return SCNetworkInterfaceGetLocalizedDisplayName(item) as String? ?? interfaceName
            }
        }
        return interfaceName
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        func check(_ condition: @autoclosure () -> Bool, _ text: String) {
            if !condition() { failures.append(text) }
        }

        check(isExternalDataInterface("en0"), "Wi-Fi powinno być liczone jako łącze zewnętrzne.")
        check(isExternalDataInterface("en8"), "USB LAN powinno być liczone jako łącze zewnętrzne.")
        check(!isExternalDataInterface("utun3"), "Tunel VPN nie może być doliczany drugi raz.")
        check(!isExternalDataInterface("awdl0"), "Interfejs lokalny Apple Wireless Direct Link nie powinien zawyżać Internetu.")
        check(counterDelta(2_000, after: 100_000_000) == 0, "Reset sterownika nie może dopisać 4 GB.")
        check(counterDelta(10_000_000_000, after: 1_000_000_000) == 9_000_000_000, "Licznik 64-bitowy gubi wiele rolloverów.")
        check(parseLinkCounters(Data([0, 0, 0, 0])).isEmpty, "Parser nie odrzuca zerowej długości.")
        check(parseLinkCounters(Data([255, 255, 0, 0])).isEmpty, "Parser nie odrzuca uciętego komunikatu.")
        var message = if_msghdr2()
        message.ifm_msglen = UInt16(MemoryLayout<if_msghdr2>.size)
        message.ifm_version = UInt8(RTM_VERSION)
        message.ifm_type = UInt8(RTM_IFINFO2)
        message.ifm_index = UInt16(if_nametoindex("lo0"))
        message.ifm_data.ifi_ibytes = 17_000_000_000
        message.ifm_data.ifi_obytes = 9_000_000_000
        let fixture = withUnsafeBytes(of: &message) { Data($0) }
        let parsed = parseLinkCounters(fixture)["lo0"]
        check(parsed?.incomingBytes == 17_000_000_000 && parsed?.outgoingBytes == 9_000_000_000,
              "Parser komunikatu jądra obcina liczniki do 32 bitów.")
        return failures
    }
}

private enum WiFiJoinResult {
    case success
    case credentialsRequired
    case failure(String)
}

private enum WiFiProbe {
    static func capture() -> WiFiState {
        guard let interface = CWWiFiClient.shared().interface() else {
            return WiFiState(connection: .unavailable, interfaceName: nil, networkName: nil, rssi: nil)
        }
        guard interface.powerOn() else {
            return WiFiState(
                connection: .poweredOff,
                interfaceName: interface.interfaceName,
                networkName: nil,
                rssi: nil
            )
        }

        let rssi = interface.rssiValue()
        guard rssi != 0 else {
            return WiFiState(
                connection: .disconnected,
                interfaceName: interface.interfaceName,
                networkName: nil,
                rssi: nil
            )
        }
        return WiFiState(
            connection: .connected,
            interfaceName: interface.interfaceName,
            networkName: interface.ssid(),
            rssi: rssi
        )
    }

    static func networks(named name: String? = nil, includeHidden: Bool = false) throws -> WiFiScanResult {
        guard let interface = CWWiFiClient.shared().interface() else {
            return WiFiScanResult(networks: [], namesAreRestricted: false)
        }
        let networks = try interface.scanForNetworks(withName: name, includeHidden: includeHidden)
        var strongestByName: [String: CWNetwork] = [:]
        for network in networks {
            guard let name = network.ssid, !name.isEmpty else { continue }
            if let existing = strongestByName[name], existing.rssiValue >= network.rssiValue {
                continue
            }
            strongestByName[name] = network
        }
        let options = strongestByName.values.map { network in
            WiFiNetworkOption(
                id: network.ssid ?? UUID().uuidString,
                name: network.ssid ?? "Sieć ukryta",
                signal: network.rssiValue,
                secured: !network.supportsSecurity(.none),
                network: network
            )
        }
        .sorted { lhs, rhs in
            if lhs.signal != rhs.signal { return lhs.signal > rhs.signal }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        return WiFiScanResult(
            networks: options,
            namesAreRestricted: !networks.isEmpty && options.isEmpty
        )
    }

    static func connectSavedNetwork(named name: String) -> WiFiJoinResult {
        if isConnected(capture(), to: name) { return .success }
        guard let interfaceName = CWWiFiClient.shared().interface()?.interfaceName else {
            return .failure("Interfejs Wi-Fi jest niedostępny.")
        }
        let result = CommandRunner.run(
            "/usr/sbin/networksetup", ["-setairportnetwork", interfaceName, name], timeout: 25
        )
        if waitForConnection(named: name, timeout: result.exitCode == 0 ? 4 : 0) { return .success }
        return .failure("Nie udało się potwierdzić połączenia z siecią.")
    }

    static func connect(to option: WiFiNetworkOption, password: String?) -> WiFiJoinResult {
        if isConnected(capture(), to: option.name) { return .success }
        guard let interface = CWWiFiClient.shared().interface() else {
            return .failure("Interfejs Wi-Fi jest niedostępny.")
        }
        do {
            try interface.associate(to: option.network, password: password)
            return waitForConnection(named: option.name) ? .success
                : .failure("Nie udało się potwierdzić połączenia. Spróbuj ponownie.")
        } catch {
            if isConnected(capture(), to: option.name) { return .success }
            if needsPassword(error as NSError) { return .credentialsRequired }
            return .failure("Sieć nie odpowiedziała lub macOS odmówił połączenia. Spróbuj ponownie.")
        }
    }

    static func isConnected(_ state: WiFiState, to name: String) -> Bool {
        state.connection == .connected && WiFiIdentity.matches(state.networkName, name)
    }

    private static func waitForConnection(named name: String, timeout: TimeInterval = 4) -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        repeat {
            if isConnected(capture(), to: name) { return true }
            if ProcessInfo.processInfo.systemUptime >= deadline { return false }
            Thread.sleep(forTimeInterval: 0.2)
        } while true
    }

    private static func needsPassword(_ error: NSError) -> Bool {
        // Challenge/PMK rejection is evidence about credentials; a timeout is not.
        error.domain == CWErrorDomain && [-3912, -3924].contains(error.code)
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let connected = WiFiState(connection: .connected, interfaceName: "en0", networkName: "Studio", rssi: -40)
        if !isConnected(connected, to: "Studio") || isConnected(connected, to: "Other") {
            failures.append("wynik połączenia nie weryfikuje docelowego SSID")
        }
        if needsPassword(NSError(domain: CWErrorDomain, code: -3905))
            || needsPassword(NSError(domain: CWErrorDomain, code: -3930))
            || !needsPassword(NSError(domain: CWErrorDomain, code: -3924)) {
            failures.append("timeout lub brak uprawnień jest mylony z błędnym hasłem")
        }
        return failures
    }

}

private enum SystemProbe {
    static func cpuCounter() -> CPUCounter? {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let user = UInt64(info.cpu_ticks.0)
        let system = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)
        let active = user + system + nice
        return CPUCounter(active: active, total: active + idle)
    }

    static func coreCounters() -> [CPUCounter]? {
        var processorCount: natural_t = 0
        var information: processor_info_array_t?
        var informationCount: mach_msg_type_number_t = 0
        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &processorCount,
            &information,
            &informationCount
        )
        guard result == KERN_SUCCESS, let information else { return nil }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: information),
                vm_size_t(informationCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            )
        }

        let values = UnsafeBufferPointer(start: information, count: Int(informationCount))
        return (0..<Int(processorCount)).map { index in
            let offset = index * Int(CPU_STATE_MAX)
            // Mach returns unsigned tick counts through a signed integer_t buffer.
            let user = UInt64(UInt32(bitPattern: values[offset]))
            let system = UInt64(UInt32(bitPattern: values[offset + 1]))
            let idle = UInt64(UInt32(bitPattern: values[offset + 2]))
            let nice = UInt64(UInt32(bitPattern: values[offset + 3]))
            let active = user + system + nice
            return CPUCounter(active: active, total: active + idle)
        }
    }

    static func memory() -> (used: UInt64, total: UInt64)? {
        var info = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS else { return nil }

        let total = ProcessInfo.processInfo.physicalMemory
        let usedPages = UInt64(info.active_count)
            + UInt64(info.wire_count)
            + UInt64(info.compressor_page_count)
        let used = min(total, usedPages * UInt64(pageSize))
        return (used, total)
    }

    static func applicationUsage() -> (cpu: [ProcessUsage], memory: [ProcessUsage]) {
        let result = CommandRunner.run("/bin/ps", ["-axo", "pid=,%cpu=,rss=,comm="], timeout: 5)
        guard result.exitCode == 0 else { return ([], []) }
        let text = result.stdout
        var applications: [String: ProcessUsage] = [:]
        for line in text.components(separatedBy: .newlines) {
            let fields = line.split(
                maxSplits: 3,
                omittingEmptySubsequences: true,
                whereSeparator: \.isWhitespace
            )
            guard fields.count == 4,
                  let cpu = Double(fields[1]),
                  let memoryKB = UInt64(fields[2]),
                  let name = applicationName(from: String(fields[3])) else {
                continue
            }
            let existing = applications[name]
            applications[name] = ProcessUsage(
                id: name,
                name: name,
                cpu: (existing?.cpu ?? 0) + cpu,
                memoryBytes: (existing?.memoryBytes ?? 0) + memoryKB * 1024
            )
        }
        let items = Array(applications.values)
        return (
            cpu: items.sorted { $0.cpu == $1.cpu ? $0.name < $1.name : $0.cpu > $1.cpu }.prefix(8).map { $0 },
            memory: items.sorted { $0.memoryBytes == $1.memoryBytes ? $0.name < $1.name : $0.memoryBytes > $1.memoryBytes }.prefix(8).map { $0 }
        )
    }

    fileprivate static func applicationName(from command: String) -> String? {
        guard let range = command.range(of: ".app/") else {
            let name = URL(fileURLWithPath: command).lastPathComponent
            return name.isEmpty ? nil : name
        }
        let bundleEnd = command.index(range.lowerBound, offsetBy: 4)
        let bundlePath = String(command[..<bundleEnd])
        let name = URL(fileURLWithPath: bundlePath)
            .deletingPathExtension()
            .lastPathComponent
        return name.isEmpty ? nil : name
    }
}

private enum RateDisplayUnit: String, CaseIterable, Identifiable {
    case megabytes = "MB/s"
    case megabits = "Mb/s"
    case kilobytes = "KB/s"

    static let storageKey = "transfer-v1.display-unit"
    var id: String { rawValue }

    var description: String {
        switch self {
        case .megabytes: return "megabajty"
        case .megabits: return "megabity"
        case .kilobytes: return "kilobajty"
        }
    }

    static func current() -> RateDisplayUnit {
        guard let stored = UserDefaults.standard.string(forKey: storageKey),
              let unit = RateDisplayUnit(rawValue: stored) else {
            return .megabytes
        }
        return unit
    }
}

private enum RateFormatter {
    private static let kilobyte = 1_000.0
    private static let megabyte = 1_000_000.0

    private static let detailedNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter
    }()

    private static let wholeNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        return formatter
    }()

    private static let megabyteNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 3
        formatter.minimumFractionDigits = 2
        return formatter
    }()

    static func menu(_ bytesPerSecond: Double, unit: RateDisplayUnit) -> String {
        let scaled: Double
        switch unit {
        case .kilobytes: scaled = max(0, bytesPerSecond) / kilobyte
        case .megabytes: scaled = max(0, bytesPerSecond) / megabyte
        case .megabits: scaled = max(0, bytesPerSecond) * 8 / megabyte
        }
        // Fit a fixed menu-bar slot without hiding the selected unit.
        let precision = unit == .kilobytes ? 0 : scaled < 1 ? 3 : scaled < 100 ? 2 : scaled < 1000 ? 1 : 0
        let value = scaled < 100_000
            ? String(format: "%.*f", precision, scaled).replacingOccurrences(of: ".", with: ",")
            : String(format: "%.0e", scaled)
        return "\(value) \(unit.rawValue)"
    }

    static func detailed(_ bytesPerSecond: Double, unit: RateDisplayUnit) -> String {
        switch unit {
        case .kilobytes:
            return "\(number(bytesPerSecond / kilobyte)) \(unit.rawValue)"
        case .megabytes:
            return "\(megabytes(bytesPerSecond / megabyte)) \(unit.rawValue)"
        case .megabits:
            return "\(megabytes(bytesPerSecond * 8 / megabyte)) \(unit.rawValue)"
        }
    }

    static func axisValue(_ bytesPerSecond: Double, unit: RateDisplayUnit) -> String {
        if bytesPerSecond < 1 {
            return "0"
        }
        switch unit {
        case .kilobytes:
            return number(bytesPerSecond / kilobyte)
        case .megabytes:
            if bytesPerSecond < 10_000 {
                return String(format: "%.4f", bytesPerSecond / megabyte)
                    .replacingOccurrences(of: ".", with: ",")
            }
            return megabytes(bytesPerSecond / megabyte)
        case .megabits:
            return megabytes(bytesPerSecond * 8 / megabyte)
        }
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        if detailed(0, unit: .kilobytes) != "0 KB/s" {
            failures.append("zerowy odczyt KB/s zmienił format")
        }
        if !detailed(1_024 * 1_024, unit: .kilobytes).hasSuffix(" KB/s") {
            failures.append("tryb KB/s dynamicznie zmienił jednostkę")
        }
        if !detailed(2_048, unit: .megabytes).hasSuffix(" MB/s") {
            failures.append("tryb MB/s dynamicznie zmienił jednostkę")
        }
        if detailed(1_000_000, unit: .megabits) != "8,00 Mb/s" {
            failures.append("przeliczenie megabajtów na megabity jest niepoprawne")
        }
        let lowScale = [0.0, 500, 1000, 1500, 2000].map { axisValue($0, unit: .megabytes) }
        if Set(lowScale).count != lowScale.count || lowScale[1] != "0,0005" {
            failures.append("powtórzone etykiety na osi małego transferu w MB/s")
        }
        return failures
    }

    private static func number(_ value: Double) -> String {
        detailedNumber.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func whole(_ value: Double) -> String {
        wholeNumber.string(from: NSNumber(value: value)) ?? "\(Int(value.rounded()))"
    }

    private static func megabytes(_ value: Double) -> String {
        megabyteNumber.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

private enum MetricFormatter {
    private static let gibibyte = 1024.0 * 1024 * 1024

    static func percent(_ ratio: Double) -> String {
        "\(Int((max(0, min(ratio, 1)) * 100).rounded()))%"
    }

    static func gigabytes(_ bytes: UInt64) -> String {
        String(format: "%.1f", Double(bytes) / gibibyte)
            .replacingOccurrences(of: ".", with: ",") + " GB"
    }

    static func mobileData(_ bytes: UInt64) -> String {
        let kilobyte = 1_000.0
        let megabyte = 1_000_000.0
        let gigabyte = 1_000_000_000.0
        if bytes < UInt64(megabyte) {
            return "\(Int((Double(bytes) / kilobyte).rounded())) KB"
        }
        if bytes < UInt64(gigabyte) {
            return "\(Int((Double(bytes) / megabyte).rounded())) MB"
        }
        return String(format: "%.2f", Double(bytes) / gigabyte)
            .replacingOccurrences(of: ".", with: ",") + " GB"
    }

    static func applicationMemory(_ bytes: UInt64) -> String {
        let megabyte = 1024.0 * 1024
        let gigabyte = megabyte * 1024
        if bytes < UInt64(gigabyte) {
            return "\(Int((Double(bytes) / megabyte).rounded())) MB"
        }
        return String(format: "%.1f", Double(bytes) / gigabyte)
            .replacingOccurrences(of: ".", with: ",") + " GB"
    }
}

private enum WeatherDisplay {
    static func temperature(_ value: Double?) -> String {
        guard let value else { return "--°C" }
        return "\(Int(value.rounded()))°C"
    }

    static func symbol(for code: Int?, isDay: Bool = true) -> String {
        guard let code else { return "cloud.sun.fill" }
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67, 80, 81, 82: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    static func description(for code: Int?) -> String {
        guard let code else { return "Brak danych" }
        switch code {
        case 0: return "Bezchmurnie"
        case 1, 2: return "Częściowe zachmurzenie"
        case 3: return "Pochmurno"
        case 45, 48: return "Mgła"
        case 51, 53, 55, 56, 57: return "Mżawka"
        case 61, 63, 65, 66, 67, 80, 81, 82: return "Deszcz"
        case 71, 73, 75, 77, 85, 86: return "Śnieg"
        case 95, 96, 99: return "Burza"
        default: return "Zmienna pogoda"
        }
    }

    static func wind(_ value: Double?) -> String {
        guard let value else { return "-- km/h" }
        return "\(Int(value.rounded())) km/h"
    }

    static func rainfall(_ value: Double?) -> String {
        guard let value else { return "-- mm" }
        return String(format: "%.1f mm", value).replacingOccurrences(of: ".", with: ",")
    }

    static func micrograms(_ value: Double?) -> String {
        guard let value else { return "-- µg/m³" }
        return String(format: "%.1f µg/m³", value).replacingOccurrences(of: ".", with: ",")
    }

    static func precipitationLabel(for hour: ForecastHour) -> String {
        if let probability = hour.precipitationProbability {
            return "\(probability)%"
        }
        guard let precipitation = hour.precipitation else { return "--" }
        if precipitation < 0.1 {
            return "0 mm"
        }
        return rainfall(precipitation)
    }

    static func secondarySymbolColor(for code: Int?) -> Color {
        guard let code else { return Color(hex: 0xFFF5D9).opacity(0.92) }
        switch code {
        case 0, 1, 2:
            return Color(hex: 0xFFF5D9).opacity(0.96)
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
            return Color(hex: 0x00A5FF).opacity(0.96)
        case 71, 73, 75, 77, 85, 86:
            return Color(hex: 0xE2F1FF).opacity(0.98)
        case 95, 96, 99:
            return Color(hex: 0xD857FF).opacity(0.92)
        default:
            return Color.secondary.opacity(0.8)
        }
    }
}

private struct WeatherGlyph: View {
    let code: Int?
    let size: CGFloat
    var isDay: Bool = true

    var body: some View {
        Image(systemName: WeatherDisplay.symbol(for: code, isDay: isDay))
            .font(.system(size: size, weight: .semibold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                Color.primary.opacity(0.94),
                WeatherDisplay.secondarySymbolColor(for: code)
            )
    }
}

private enum SleepService {
    static var sudoersFile: String { "/private/etc/sudoers.d/szlauch-pmset-\(getuid())" }
    private static let legacySudoersFiles = [
        "/private/etc/sudoers.d/szlauch-pmset",
        "/private/etc/sudoers.d/pulse-bar-pmset",
        "/private/etc/sudoers.d/sleep-toggle-pmset"
    ]

    static func readState() -> SleepState {
        let output = CommandRunner.run("/usr/bin/pmset", ["-g"])
        guard output.exitCode == 0 else {
            return SleepState(mode: .failure, configured: hasPermission())
        }
        for line in output.stdout.components(separatedBy: .newlines) {
            let fields = line.split(whereSeparator: { $0.isWhitespace })
            guard fields.count > 1, fields[0] == "SleepDisabled" else { continue }
            if fields[1] == "1" {
                return SleepState(mode: .enabled, configured: hasPermission())
            }
            if fields[1] == "0" {
                return SleepState(mode: .disabled, configured: hasPermission())
            }
        }
        return SleepState(mode: .unknown, configured: hasPermission())
    }

    static func hasPermission() -> Bool {
        guard FileManager.default.fileExists(atPath: sudoersFile)
            || legacySudoersFiles.contains(where: FileManager.default.fileExists(atPath:)) else { return false }
        return ["0", "1"].allSatisfy { value in
            CommandRunner.run("/usr/bin/sudo", ["-n", "-l", "--", "/usr/bin/pmset", "-a", "disablesleep", value], timeout: 3).exitCode == 0
        }
    }

    static func setPrevention(_ enabled: Bool) -> ActionResult {
        let result = CommandRunner.run(
            "/usr/bin/sudo",
            ["-n", "/usr/bin/pmset", "-a", "disablesleep", enabled ? "1" : "0"]
        )
        guard result.exitCode == 0 else {
            return .failure("Nie udało się zmienić blokady uśpienia.")
        }
        return .success
    }

    static func installPermission() -> ActionResult {
        let user = CommandRunner.run("/usr/bin/id", ["-un"]).stdout
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard user.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else {
            return .failure("Nie mogę bezpiecznie rozpoznać użytkownika tego Maca.")
        }

        let script = """
        set -eu
        user=\(shellQuote(user))
        file=\(shellQuote(sudoersFile))
        tmp=$(/usr/bin/mktemp /tmp/szlauch-sudoers.XXXXXX)
        trap '/bin/rm -f "$tmp"' EXIT
        /bin/chmod 0440 "$tmp"
        /usr/sbin/chown root:wheel "$tmp"
        { /bin/echo "# Created for Szlauch. Allows only this user to toggle disablesleep without another password prompt."; /bin/echo "$user ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"; } > "$tmp"
        /usr/sbin/visudo -cf "$tmp" >/dev/null
        /bin/mv "$tmp" "$file"
        /bin/chmod 0440 "$file"
        /usr/sbin/chown root:wheel "$file"
        /usr/sbin/visudo -cf /private/etc/sudoers >/dev/null
        """
        return runAdministrativeScript(
            script,
            verifies: hasPermission,
            failureText: "Nie udało się nadać jednorazowej zgody."
        )
    }

    static func removePermission() -> ActionResult {
        let user = NSUserName()
        guard user.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else {
            return .failure("Nie mogę bezpiecznie rozpoznać użytkownika tego Maca.")
        }
        let legacy = legacySudoersFiles.map(shellQuote).joined(separator: " ")
        let rule = "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
        let script = """
        set -eu
        /usr/bin/pmset -a disablesleep 0
        /bin/rm -f \(shellQuote(sudoersFile))
        rule=\(shellQuote(rule))
        for file in \(legacy); do
          [[ -f "$file" ]] || continue
          /usr/bin/grep -Fqx -- "$rule" "$file" || continue
          tmp=$(/usr/bin/mktemp /private/etc/sudoers.d/szlauch-remove.XXXXXX)
          trap '/bin/rm -f "$tmp"' EXIT
          /usr/bin/awk -v target="$rule" '$0 != target { print }' "$file" > "$tmp"
          /usr/sbin/visudo -cf "$tmp" >/dev/null
          /usr/sbin/chown root:wheel "$tmp"
          /bin/chmod 0440 "$tmp"
          /bin/mv "$tmp" "$file"
        done
        /usr/sbin/visudo -cf /private/etc/sudoers >/dev/null
        """
        return runAdministrativeScript(
            script,
            verifies: { !hasPermission() },
            failureText: "Nie udało się usunąć zgody do blokady uśpienia."
        )
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        if !isUserCancellation("0:163: execution error: User cancelled. (-128)") {
            failures.append("anulowanie po angielsku nie zostało rozpoznane")
        }
        if !isUserCancellation("execution error: Anulowano przez użytkownika. (-128)") {
            failures.append("kod anulowania -128 nie został rozpoznany")
        }
        if isUserCancellation("execution error: Permission denied. (-1743)") {
            failures.append("rzeczywisty błąd został uznany za anulowanie")
        }
        return failures
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    private static func runAdministrativeScript(
        _ script: String,
        verifies: () -> Bool,
        failureText: String
    ) -> ActionResult {
        // Keep the privileged payload in the authorization request, not in a user-writable file.
        let command = "/bin/zsh -c " + shellQuote(script)
        let osaCommand = "do shell script \(appleScriptLiteral(command)) with administrator privileges"
        let result = CommandRunner.run("/usr/bin/osascript", ["-e", osaCommand], timeout: 120)
        guard result.exitCode == 0, verifies() else {
            let text = (result.stderr + result.stdout).trimmingCharacters(in: .whitespacesAndNewlines)
            if isUserCancellation(text) {
                return .cancelled
            }
            return .failure(failureText)
        }
        return .success
    }

    private static func appleScriptLiteral(_ value: String) -> String {
        "\"" + value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private static func isUserCancellation(_ text: String) -> Bool {
        text.contains("(-128)")
            || text.localizedCaseInsensitiveContains("user cancelled")
            || text.localizedCaseInsensitiveContains("user canceled")
    }
}

private enum VPNService {
    private struct Service: Equatable {
        let id: String
        let name: String
        let connected: Bool
    }

    private static let selectedServiceKey = "vpn-v1.selected-service-id"

    static func readState() -> VPNState {
        let services = availableServices()
        guard !services.isEmpty else {
            return VPNState(mode: .unavailable, serviceID: nil, serviceName: nil)
        }
        guard let service = selectedService(in: services) else {
            return VPNState(mode: .selectionRequired, serviceID: nil, serviceName: nil)
        }
        let result = CommandRunner.run("/usr/sbin/scutil", ["--nc", "status", service.id])
        guard result.exitCode == 0,
              let line = result.stdout.components(separatedBy: .newlines).first else {
            return VPNState(mode: .failure, serviceID: service.id, serviceName: service.name)
        }

        let mode: VPNMode
        switch line.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "Connected": mode = .connected
        case "Connecting": mode = .connecting
        case "Disconnected": mode = .disconnected
        case "Disconnecting": mode = .disconnecting
        default: mode = .failure
        }
        return VPNState(mode: mode, serviceID: service.id, serviceName: service.name)
    }

    static func setConnected(_ enabled: Bool, serviceID: String?) -> ActionResult {
        guard let serviceID = serviceID ?? selectedService(in: availableServices())?.id else {
            return .failure("Nie wybrano tunelu WireGuard.")
        }
        let command = enabled ? "start" : "stop"
        let result = CommandRunner.run("/usr/sbin/scutil", ["--nc", command, serviceID])
        guard result.exitCode == 0 else {
            let text = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            return .failure(text.isEmpty ? "Nie udało się zmienić stanu VPN." : text)
        }
        return .success
    }

    private static func availableServices() -> [Service] {
        let result = CommandRunner.run("/usr/sbin/scutil", ["--nc", "list"])
        guard result.exitCode == 0 else { return [] }
        return parseServices(from: result.stdout)
    }

    private static func parseServices(from output: String) -> [Service] {
        output.components(separatedBy: .newlines).compactMap { line in
            guard line.localizedCaseInsensitiveContains("com.wireguard.macos"),
                  let idMatch = line.range(
                of: #"[A-F0-9]{8}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{12}"#,
                options: [.regularExpression, .caseInsensitive]
                  ),
                  let openingQuote = line.firstIndex(of: "\"") else {
                return nil
            }
            let nameStart = line.index(after: openingQuote)
            let remainder = line[nameStart...]
            let nameEnd = remainder.firstIndex(of: "\"")
                ?? remainder.range(of: " [VPN:")?.lowerBound
                ?? line.endIndex
            return Service(
                id: String(line[idMatch]),
                name: String(line[nameStart..<nameEnd]),
                connected: line.contains("(Connected)")
            )
        }
    }

    private static func selectedService(in services: [Service]) -> Service? {
        let savedID = UserDefaults.standard.string(forKey: selectedServiceKey)
        guard let selection = resolvedService(in: services, savedID: savedID) else {
            return nil
        }
        if selection.connected || savedID == nil || !services.contains(where: { $0.id == savedID }) {
            remember(selection)
        }
        return selection
    }

    private static func resolvedService(in services: [Service], savedID: String?) -> Service? {
        if let connected = services.first(where: \.connected) {
            return connected
        }
        if let savedID,
           let saved = services.first(where: { $0.id == savedID }) {
            return saved
        }
        if services.count == 1, let only = services.first {
            return only
        }
        return nil
    }

    private static func remember(_ service: Service) {
        guard RuntimeMode.recordsMeasurements else { return }
        UserDefaults.standard.set(service.id, forKey: selectedServiceKey)
    }

    static func selfTestFailures() -> [String] {
        let savedID = "AAAAAAAA-1111-2222-3333-BBBBBBBBBBBB"
        let activeID = "CCCCCCCC-4444-5555-6666-DDDDDDDDDDDD"
        let travelID = "EEEEEEEE-7777-8888-9999-FFFFFFFFFFFF"
        let fixture = """
        Available network connection services in the current set (*=enabled):
        * (Disconnected)   \(savedID) VPN (com.wireguard.macos) "Home Tunnel" [VPN:com.wireguard.macos]
        * (Connected)      \(activeID) VPN (com.wireguard.macos) "Work Tunnel" [VPN:com.wireguard.macos]
        * (Disconnected)   \(travelID) VPN (com.wireguard.macos) "Travel Tunnel" [VPN:com.wireguard.macos]
        * (Connected)      11111111-1111-1111-1111-111111111111 PPP --> Modem "Nie VPN" [PPP:Modem]
        """
        var failures: [String] = []
        func check(_ condition: @autoclosure () -> Bool, _ description: String) {
            if !condition() {
                failures.append(description)
            }
        }

        let parsed = parseServices(from: fixture)
        check(parsed.count == 3, "Parser powinien zachować wyłącznie trzy profile WireGuard.")
        check(parsed.first(where: { $0.id == activeID })?.name == "Work Tunnel", "Parser powinien odczytać nazwę aktywnego profilu.")
        check(resolvedService(in: parsed, savedID: savedID)?.id == activeID, "Aktywny profil powinien mieć pierwszeństwo przed zapamiętanym profilem.")

        let disconnected = parsed.map { Service(id: $0.id, name: $0.name, connected: false) }
        check(resolvedService(in: disconnected, savedID: travelID)?.id == travelID, "Zapamiętany profil powinien działać po rozłączeniu.")
        check(resolvedService(in: disconnected, savedID: nil) == nil, "Przy wielu nowych profilach aplikacja nie może zgadywać tunelu.")
        let oneProfile = [Service(id: activeID, name: "Work Tunnel", connected: false)]
        check(resolvedService(in: oneProfile, savedID: nil)?.id == activeID, "Jedyny dostępny profil powinien być wybrany automatycznie.")
        let unclosedOutput = "* (Connected)      \(travelID) VPN (com.wireguard.macos) \"Travel Tunnel [VPN:com.wireguard.macos]"
        check(parseServices(from: unclosedOutput).first?.name == "Travel Tunnel", "Parser powinien obsłużyć linię usługi bez zamykającego cudzysłowu.")
        return failures
    }
}

private enum TrafficHistoryStore {
    private static let bucketsKey = "traffic-history-v1.buckets"
    private static let hotspotResetKey = "traffic-history-v2.hotspot-reset"
    private static let savedAtKey = "traffic-history-v1.saved-at"
    private static let saveInterval: TimeInterval = 5
    private static let retentionDays = 31

    static func current(now: Date = Date(), persisting: Bool = true) -> TrafficHistoryState {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: bucketsKey),
              let decoded = try? JSONDecoder().decode([TrafficBucket].self, from: data) else {
            return .initial
        }
        let buckets = retainedBuckets(decoded, now: now)
        if persisting, buckets != decoded {
            save(buckets)
        }
        let reset = defaults.data(forKey: hotspotResetKey).flatMap {
            try? JSONDecoder().decode(HotspotReset.self, from: $0)
        }
        return TrafficHistoryState(buckets: buckets, hotspotReset: reset)
    }

    static func record(
        _ routes: [TrafficRoute: TrafficTotals],
        in history: TrafficHistoryState,
        now: Date
    ) -> TrafficHistoryState {
        let updated = adding(routes, to: history, now: now)
        let defaults = UserDefaults.standard
        let savedAt = defaults.object(forKey: savedAtKey) as? Date ?? .distantPast
        if now < savedAt || now.timeIntervalSince(savedAt) >= saveInterval {
            persist(updated, now: now)
        }
        return updated
    }

    private static func adding(
        _ routes: [TrafficRoute: TrafficTotals],
        to history: TrafficHistoryState,
        now: Date
    ) -> TrafficHistoryState {
        let minute = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        var buckets = history.buckets
        if buckets.last?.minute != minute {
            buckets = retainedBuckets(buckets, now: now)
            if buckets.last?.minute != minute {
                buckets.append(TrafficBucket(minute: minute))
            }
        }
        let index = buckets.count - 1
        for (route, totals) in routes {
            buckets[index].add(download: totals.download, upload: totals.upload, route: route)
        }
        return TrafficHistoryState(buckets: buckets, hotspotReset: history.hotspotReset)
    }

    static func clearHotspot(in history: TrafficHistoryState, now: Date = Date()) -> TrafficHistoryState {
        let updated = removingHotspot(from: history, now: now)
        persist(updated, now: now)
        return updated
    }

    static func persist(_ history: TrafficHistoryState, now: Date = Date()) {
        save(history.buckets)
        let defaults = UserDefaults.standard
        if let reset = history.hotspotReset, let data = try? JSONEncoder().encode(reset) {
            defaults.set(data, forKey: hotspotResetKey)
        } else {
            defaults.removeObject(forKey: hotspotResetKey)
        }
        defaults.set(now, forKey: savedAtKey)
    }

    static func selfTestFailures() -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        func date(_ day: Int, _ hour: Int = 12) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour))!
        }
        var today = TrafficBucket(minute: date(3))
        today.add(download: 720_000_000, upload: 41_000_000, route: .hotspot)
        today.add(download: 2_000_000, upload: 3_000_000, route: .wifi)
        var yesterday = TrafficBucket(minute: date(2))
        yesterday.add(download: 1_300_000_000, upload: 90_000_000, route: .hotspot)
        var yesterdayLater = TrafficBucket(minute: date(2, 17))
        yesterdayLater.add(download: 200_000_000, upload: 10_000_000, route: .hotspot)
        var expired = TrafficBucket(minute: date(1).addingTimeInterval(-32 * 24 * 60 * 60))
        expired.add(download: 99, upload: 99, route: .hotspot)
        let history = TrafficHistoryState(buckets: [expired, yesterday, yesterdayLater, today])
        let days = history.hotspotDays(count: 2, now: date(3, 18), calendar: calendar)
        var failures: [String] = []
        if days.first?.totals.download != 720_000_000 || days.last?.totals.download != 1_500_000_000 {
            failures.append("dzienna historia hotspotu nie rozdziela dni")
        }
        let retained = retainedBuckets(history.buckets, now: date(3, 18), calendar: calendar)
        if retained.count != 2 || retained.first?.minute != calendar.startOfDay(for: date(2)) {
            failures.append("historia hotspotu nie kompaktuje starych dni ani nie usuwa danych po 31 dniach")
        }
        let cleared = removingHotspot(from: history, now: date(3, 18), calendar: calendar)
        let expected = TrafficHistoryState(buckets: retained)
        if cleared.hotspotDays(now: date(3, 18), calendar: calendar).contains(where: { $0.totals.total != 0 })
            || cleared.totals().total != expected.totals().total
            || cleared.totals(for: .hotspot).total != expected.totals(for: .hotspot).total {
            failures.append("reset hotspotu narusza dane całego ruchu")
        }
        var newMinute = TrafficBucket(minute: date(3, 19))
        newMinute.add(download: 123_000, upload: 45_000, route: .hotspot)
        let afterReset = TrafficHistoryState(buckets: cleared.buckets + [newMinute], hotspotReset: cleared.hotspotReset)
        if afterReset.hotspotDays(now: date(3, 20), calendar: calendar).first?.totals.download != 123_000 {
            failures.append("nowy transfer po resecie nie jest liczony od zera")
        }
        let compacted = TrafficHistoryState(
            buckets: retainedBuckets(afterReset.buckets, now: date(4, 12), calendar: calendar),
            hotspotReset: cleared.hotspotReset
        )
        if compacted.hotspotDays(count: 2, now: date(4, 12), calendar: calendar).last?.totals.download != 123_000 {
            failures.append("kompakcja dnia gubi bazę resetu hotspotu")
        }
        let resetAgain = removingHotspot(from: afterReset, now: date(3, 21), calendar: calendar)
        if resetAgain.totals().total != afterReset.totals().total
            || resetAgain.hotspotDays(now: date(3, 21), calendar: calendar).first?.totals.total != 0 {
            failures.append("kolejny reset narusza sumy")
        }
        let midnight = calendar.startOfDay(for: date(4))
        var previousMinute = TrafficBucket(minute: midnight.addingTimeInterval(-5 * 60))
        previousMinute.add(download: 60_000_000, upload: 0, route: .wifi)
        var midnightMinute = TrafficBucket(minute: midnight)
        midnightMinute.add(download: 1_000_000, upload: 0, route: .wifi)
        let nextDay = midnight.addingTimeInterval(5 * 60)
        let crossing = TrafficHistoryState(buckets: retainedBuckets([previousMinute, midnightMinute], now: nextDay, calendar: calendar))
        let window = TrafficWindow.make(from: crossing, rateHistory: .initial, range: .quarterHour, now: nextDay)
        if window.totals.download != 61_000_000 { failures.append("okno 15 min traci ruch o północy") }
        let dayWindow = TrafficWindow.make(from: crossing, rateHistory: .initial, range: .today, now: nextDay)
        if dayWindow.maximumDownload == 0 { failures.append("prawdziwa próbka z 00:00 zniknęła z wykresu") }

        let dayStart = Calendar.current.startOfDay(for: date(3))
        var firstMinute = TrafficBucket(minute: dayStart)
        firstMinute.add(download: 60_000_000, upload: 600_000, route: .wifi)
        var nextQuarter = TrafficBucket(minute: dayStart.addingTimeInterval(900))
        nextQuarter.add(download: 120_000_000, upload: 0, route: .hotspot)
        func dailyWindow(at seconds: TimeInterval) -> TrafficWindow {
            TrafficWindow.make(
                from: TrafficHistoryState(buckets: [firstMinute, nextQuarter]),
                rateHistory: .initial, range: .today, now: dayStart.addingTimeInterval(seconds)
            )
        }
        let first = dailyWindow(at: 60)
        if first.maximumDownload != 1_000_000 || first.maximumUpload != 10_000 ||
            first.maximumDownload != first.averageDownload {
            failures.append("pierwsza minuta jest dzielona przez cały kwadrans")
        }
        let boundary = dailyWindow(at: 900)
        if boundary.chartSamples.count != 2 || boundary.chartSamples.first?.download != 60_000_000.0 / 900 {
            failures.append("próbka z 00:15 zmienia poprzedni kwadrans")
        }
        let partial = dailyWindow(at: 960)
        if partial.maximumDownload != 2_000_000 || partial.totals.download != 180_000_000 {
            failures.append("błędna prędkość w niepełnym kwadransie")
        }
        let overlap = TrafficWindow.make(
            from: TrafficHistoryState(buckets: [firstMinute, nextQuarter]),
            rateHistory: .initial, range: .quarterHour, now: dayStart.addingTimeInterval(930)
        )
        if !overlap.hasPartialMinute || overlap.totals.download != 150_000_000 ||
            overlap.totals.upload != 300_000 || first.hasPartialMinute {
            failures.append("niepoprawna część pierwszej minuty okna")
        }
        let tick = adding([
            .wifi: TrafficTotals(download: 10, upload: 1),
            .other: TrafficTotals(download: 20, upload: 2)
        ], to: .initial, now: dayStart.addingTimeInterval(59.9))
        let sameMinute = adding([.wifi: TrafficTotals(download: 4, upload: 1)],
                                to: tick, now: dayStart.addingTimeInterval(59.99))
        let following = adding([.hotspot: TrafficTotals(download: 3, upload: 2)],
                               to: sameMinute, now: dayStart.addingTimeInterval(60))
        if tick.buckets.count != 1 || tick.totals().download != 30 || following.buckets.count != 2 ||
            following.buckets.first?.wifiDownload != 14 || following.totals().upload != 6 ||
            following.buckets.last?.hotspotDownload != 3 {
            failures.append("próbka z wielu interfejsów zmienia sumy na granicy minuty")
        }
        if let encoded = try? JSONEncoder().encode(cleared.hotspotReset),
           let decoded = try? JSONDecoder().decode(HotspotReset.self, from: encoded),
           decoded.download != 720_000_000 {
            failures.append("baza resetu nie przechodzi zapisu/odczytu")
        }
        return failures
    }

    private static func removingHotspot(
        from history: TrafficHistoryState,
        now: Date,
        calendar: Calendar = .current
    ) -> TrafficHistoryState {
        let buckets = retainedBuckets(history.buckets, now: now, calendar: calendar)
        let day = calendar.startOfDay(for: now)
        let totals = TrafficHistoryState(buckets: buckets).todayTotals(for: .hotspot, now: now, calendar: calendar)
        return TrafficHistoryState(
            buckets: buckets,
            hotspotReset: HotspotReset(day: day, download: totals.download, upload: totals.upload)
        )
    }

    private static func retainedBuckets(
        _ buckets: [TrafficBucket],
        now: Date,
        calendar: Calendar = .current
    ) -> [TrafficBucket] {
        let today = calendar.startOfDay(for: now)
        let cutoff = calendar.date(byAdding: .day, value: -(retentionDays - 1), to: today) ?? today
        let candidates = buckets.filter { $0.minute >= cutoff && $0.minute <= now }
        var daily: [Date: TrafficBucket] = [:]
        var currentDay: [TrafficBucket] = []
        for bucket in candidates {
            guard bucket.minute < today && bucket.minute < now.addingTimeInterval(-61 * 60) else {
                currentDay.append(bucket)
                continue
            }
            let day = calendar.startOfDay(for: bucket.minute)
            var aggregate = daily[day] ?? TrafficBucket(minute: day)
            aggregate.isAggregate = true
            for route in [TrafficRoute.wifi, .hotspot, .other] {
                let values = bucket.totals(for: route)
                aggregate.add(download: values.download, upload: values.upload, route: route)
            }
            daily[day] = aggregate
        }
        return daily.values.sorted(by: { $0.minute < $1.minute })
            + currentDay.sorted(by: { $0.minute < $1.minute })
    }

    private static func save(_ buckets: [TrafficBucket]) {
        guard let data = try? JSONEncoder().encode(buckets) else { return }
        UserDefaults.standard.set(data, forKey: bucketsKey)
    }
}

private enum TrafficRateHistoryStore {
    private static let samplesKey = "traffic-rate-history-v1.samples"
    private static let savedAtKey = "traffic-rate-history-v1.saved-at"
    private static let retention: TimeInterval = 60 * 60 + 60
    private static let saveInterval: TimeInterval = 30

    static func current(now: Date = Date(), persisting: Bool = true) -> TrafficRateHistoryState {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: samplesKey),
              let decoded = try? JSONDecoder().decode([TrafficRateSample].self, from: data) else {
            return .initial
        }
        let cutoff = now.addingTimeInterval(-retention)
        let samples = decoded.filter { $0.timestamp >= cutoff && $0.timestamp <= now }
        if persisting, samples.count != decoded.count {
            save(samples)
        }
        return TrafficRateHistoryState(samples: samples)
    }

    static func record(
        download: Double,
        upload: Double,
        in history: TrafficRateHistoryState,
        now: Date = Date()
    ) -> TrafficRateHistoryState {
        let cutoff = now.addingTimeInterval(-retention)
        var samples = history.samples.filter { $0.timestamp >= cutoff && $0.timestamp <= now }
        samples.append(TrafficRateSample(timestamp: now, download: download, upload: upload))
        let defaults = UserDefaults.standard
        let savedAt = defaults.object(forKey: savedAtKey) as? Date ?? .distantPast
        let updated = TrafficRateHistoryState(samples: samples)
        if now < savedAt || now.timeIntervalSince(savedAt) >= saveInterval {
            persist(updated, now: now)
        }
        return updated
    }

    static func persist(_ history: TrafficRateHistoryState, now: Date = Date()) {
        save(history.samples)
        UserDefaults.standard.set(now, forKey: savedAtKey)
    }

    private static func save(_ samples: [TrafficRateSample]) {
        guard let data = try? JSONEncoder().encode(samples) else { return }
        UserDefaults.standard.set(data, forKey: samplesKey)
    }
}

private enum WeatherSourceStore {
    private static let sourceKey = "weather-v1.source"

    static func current() -> WeatherSource {
        guard let value = UserDefaults.standard.string(forKey: sourceKey),
              let source = WeatherSource(rawValue: value) else {
            return .openMeteo
        }
        return source
    }

    static func set(_ source: WeatherSource) {
        UserDefaults.standard.set(source.rawValue, forKey: sourceKey)
    }
}

private enum WeatherPlaceStore {
    private static let nameKey = "weather-v1.device-place.name"
    private static let latitudeKey = "weather-v1.device-place.latitude"
    private static let longitudeKey = "weather-v1.device-place.longitude"

    static func deviceLocation() -> WeatherPlace? {
        let defaults = UserDefaults.standard
        guard let name = defaults.string(forKey: nameKey),
              defaults.object(forKey: latitudeKey) != nil,
              defaults.object(forKey: longitudeKey) != nil else {
            return nil
        }
        return WeatherPlace(
            name: name,
            latitude: defaults.double(forKey: latitudeKey),
            longitude: defaults.double(forKey: longitudeKey),
            usesDeviceLocation: true
        )
    }

    static func setDeviceLocation(_ place: WeatherPlace) {
        guard place.usesDeviceLocation else { return }
        let defaults = UserDefaults.standard
        defaults.set(place.name, forKey: nameKey)
        defaults.set(place.latitude, forKey: latitudeKey)
        defaults.set(place.longitude, forKey: longitudeKey)
    }
}

private enum WeatherService {
    private struct OpenMeteoResponse: Decodable {
        struct Current: Decodable {
            let time: String
            let is_day: Int?
            let temperature_2m: Double
            let apparent_temperature: Double?
            let weather_code: Int
            let precipitation: Double?
            let wind_speed_10m: Double
            let wind_gusts_10m: Double?
        }

        struct Hourly: Decodable {
            let time: [String]
            let is_day: [Int]?
            let temperature_2m: [Double]
            let precipitation_probability: [Int?]
            let precipitation: [Double?]
            let weather_code: [Int]
            let wind_speed_10m: [Double]
            let wind_gusts_10m: [Double?]
        }

        let current: Current
        let hourly: Hourly
        let timezone: String?
    }

    private struct MetNoResponse: Decodable {
        struct Properties: Decodable {
            let timeseries: [Moment]
        }

        struct Moment: Decodable {
            struct DataPoint: Decodable {
                struct Instant: Decodable {
                    struct Details: Decodable {
                        let air_temperature: Double
                        let wind_speed: Double
                        let wind_speed_of_gust: Double?
                        let cloud_area_fraction: Double?
                    }

                    let details: Details
                }

                struct Period: Decodable {
                    struct Summary: Decodable {
                        let symbol_code: String?
                    }
                    struct Details: Decodable {
                        let precipitation_amount: Double?
                    }

                    let summary: Summary?
                    let details: Details?
                }

                let instant: Instant
                let next_1_hours: Period?
            }

            let time: String
            let data: DataPoint
        }

        let properties: Properties
    }

    private struct AirQualityResponse: Decodable {
        struct Current: Decodable {
            let european_aqi: Int?
            let pm2_5: Double?
            let pm10: Double?
            let uv_index: Double?
        }

        let current: Current?
    }

    private struct GeocodingResponse: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
            let admin1: String?
            let country: String?
        }

        let results: [Result]?
    }

    static func fetchAirQuality(
        for place: WeatherPlace,
        retriesRemaining: Int = 1,
        completion: @escaping (AirQualitySnapshot?) -> Void
    ) {
        var components = URLComponents(
            string: "https://air-quality-api.open-meteo.com/v1/air-quality"
        )
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: "\(place.latitude)"),
            URLQueryItem(name: "longitude", value: "\(place.longitude)"),
            URLQueryItem(name: "current", value: "european_aqi,pm2_5,pm10,uv_index"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        URLSession.shared.dataTask(with: request) { data, result, _ in
            guard let http = result as? HTTPURLResponse, http.statusCode == 200,
                  let data,
                  let response = try? JSONDecoder().decode(AirQualityResponse.self, from: data),
                  let current = response.current else {
                guard retriesRemaining > 0 else {
                    completion(nil)
                    return
                }
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.7) {
                    fetchAirQuality(
                        for: place,
                        retriesRemaining: retriesRemaining - 1,
                        completion: completion
                    )
                }
                return
            }
            completion(
                AirQualitySnapshot(
                    europeanAQI: current.european_aqi,
                    pm25: current.pm2_5,
                    pm10: current.pm10,
                    uvIndex: current.uv_index
                )
            )
        }.resume()
    }

    static func findPlace(named query: String, completion: @escaping (WeatherPlace?) -> Void) {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "pl"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components?.url else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        URLSession.shared.dataTask(with: request) { data, result, _ in
            guard let http = result as? HTTPURLResponse, http.statusCode == 200,
                  let data,
                  let response = try? JSONDecoder().decode(GeocodingResponse.self, from: data),
                  let result = response.results?.first else {
                completion(nil)
                return
            }
            let qualifier = result.admin1 ?? result.country
            let name = qualifier.map { "\(result.name), \($0)" } ?? result.name
            completion(
                WeatherPlace(
                    name: name,
                    latitude: result.latitude,
                    longitude: result.longitude,
                    usesDeviceLocation: false
                )
            )
        }.resume()
    }

    static func fetch(
        for place: WeatherPlace,
        source: WeatherSource,
        completion: @escaping (WeatherState?) -> Void
    ) {
        switch source {
        case .openMeteo, .icon:
            fetchOpenMeteo(
                for: place,
                source: source,
                retriesRemaining: 1,
                completion: completion
            )
        case .metNo:
            fetchMetNo(for: place, retriesRemaining: 1, completion: completion)
        }
    }

    private static func fetchOpenMeteo(
        for place: WeatherPlace,
        source: WeatherSource,
        retriesRemaining: Int,
        completion: @escaping (WeatherState?) -> Void
    ) {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: "\(place.latitude)"),
            URLQueryItem(name: "longitude", value: "\(place.longitude)"),
            URLQueryItem(
                name: "current",
                value: "temperature_2m,apparent_temperature,weather_code,precipitation,wind_speed_10m,wind_gusts_10m,is_day"
            ),
            URLQueryItem(
                name: "hourly",
                value: "temperature_2m,precipitation_probability,precipitation,weather_code,wind_speed_10m,wind_gusts_10m,is_day"
            ),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        if source == .icon {
            components?.queryItems?.append(URLQueryItem(name: "models", value: "icon_seamless"))
        }
        guard let url = components?.url else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        URLSession.shared.dataTask(with: request) { data, result, _ in
            guard let http = result as? HTTPURLResponse, http.statusCode == 200,
                  let data,
                  let response = try? JSONDecoder().decode(OpenMeteoResponse.self, from: data) else {
                retryOpenMeteo(
                    for: place,
                    source: source,
                    retriesRemaining: retriesRemaining,
                    completion: completion
                )
                return
            }

            let startIndex = response.hourly.time.firstIndex {
                $0 >= response.current.time
            } ?? 0
            let lastIndex = min(startIndex + 24, response.hourly.time.count)
            let dateFormatter = DateFormatter()
            dateFormatter.locale = Locale(identifier: "en_US_POSIX")
            dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
            dateFormatter.timeZone = response.timezone.flatMap(TimeZone.init(identifier:))
                ?? .autoupdatingCurrent
            let hours = (startIndex..<lastIndex).compactMap { index -> ForecastHour? in
                guard response.hourly.temperature_2m.indices.contains(index),
                      response.hourly.precipitation_probability.indices.contains(index),
                      response.hourly.precipitation.indices.contains(index),
                      response.hourly.weather_code.indices.contains(index),
                      response.hourly.wind_speed_10m.indices.contains(index),
                      response.hourly.wind_gusts_10m.indices.contains(index) else {
                    return nil
                }
                return ForecastHour(
                    time: response.hourly.time[index],
                    date: dateFormatter.date(from: response.hourly.time[index]),
                    temperature: response.hourly.temperature_2m[index],
                    precipitationProbability: response.hourly.precipitation_probability[index],
                    precipitation: response.hourly.precipitation[index],
                    windSpeed: response.hourly.wind_speed_10m[index],
                    windGusts: response.hourly.wind_gusts_10m[index],
                    weatherCode: response.hourly.weather_code[index],
                    precipitationStart: precipitationStart(for: dateFormatter.date(from: response.hourly.time[index]), source: source),
                    isDay: response.hourly.is_day.flatMap { $0.indices.contains(index) ? $0[index] == 1 : nil } ?? true
                )
            }
            completion(
                WeatherState(
                    mode: .ready,
                    place: place,
                    temperature: response.current.temperature_2m,
                    apparentTemperature: response.current.apparent_temperature,
                    weatherCode: response.current.weather_code,
                    windSpeed: response.current.wind_speed_10m,
                    windGusts: response.current.wind_gusts_10m,
                    precipitation: response.current.precipitation,
                    hours: hours,
                    outlook: outlook(for: hours, source: source),
                    source: source,
                    fetchedAt: Date(),
                    isDay: response.current.is_day != 0
                )
            )
        }.resume()
    }

    private static func retryOpenMeteo(
        for place: WeatherPlace,
        source: WeatherSource,
        retriesRemaining: Int,
        completion: @escaping (WeatherState?) -> Void
    ) {
        guard retriesRemaining > 0 else {
            completion(nil)
            return
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.7) {
            fetchOpenMeteo(
                for: place,
                source: source,
                retriesRemaining: retriesRemaining - 1,
                completion: completion
            )
        }
    }

    private static func fetchMetNo(
        for place: WeatherPlace,
        retriesRemaining: Int,
        completion: @escaping (WeatherState?) -> Void
    ) {
        var components = URLComponents(
            string: "https://api.met.no/weatherapi/locationforecast/2.0/compact"
        )
        components?.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.4f", place.latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.4f", place.longitude))
        ]
        guard let url = components?.url else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.5.0"
        request.setValue("Szlauch/\(version) (https://github.com/jakiesluchawki/SZLAUCH)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let data,
                  let result = try? JSONDecoder().decode(MetNoResponse.self, from: data) else {
                guard retriesRemaining > 0 else {
                    completion(nil)
                    return
                }
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.7) {
                    fetchMetNo(
                        for: place,
                        retriesRemaining: retriesRemaining - 1,
                        completion: completion
                    )
                }
                return
            }

            let now = Date().addingTimeInterval(-3600)
            let isoFormatter = ISO8601DateFormatter()
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "pl_PL")
            formatter.dateFormat = "HH:mm"
            let hours = result.properties.timeseries.compactMap { moment -> ForecastHour? in
                guard let date = isoFormatter.date(from: moment.time),
                      date >= now,
                      let period = moment.data.next_1_hours else {
                    return nil
                }
                return ForecastHour(
                    time: formatter.string(from: date),
                    date: date,
                    temperature: moment.data.instant.details.air_temperature,
                    precipitationProbability: nil,
                    precipitation: period.details?.precipitation_amount,
                    windSpeed: moment.data.instant.details.wind_speed * 3.6,
                    windGusts: moment.data.instant.details.wind_speed_of_gust.map { $0 * 3.6 },
                    weatherCode: metNoWeatherCode(
                        symbol: period.summary?.symbol_code,
                        cloudCoverage: moment.data.instant.details.cloud_area_fraction
                    ),
                    precipitationStart: date,
                    isDay: !(period.summary?.symbol_code?.hasSuffix("_night") ?? false)
                )
            }.prefix(24).map { $0 }
            guard let current = hours.first else {
                completion(nil)
                return
            }
            completion(
                WeatherState(
                    mode: .ready,
                    place: place,
                    temperature: current.temperature,
                    apparentTemperature: nil,
                    weatherCode: current.weatherCode,
                    windSpeed: current.windSpeed,
                    windGusts: current.windGusts,
                    precipitation: current.precipitation,
                    hours: hours,
                    outlook: outlook(for: hours, source: .metNo),
                    source: .metNo,
                    fetchedAt: Date(),
                    isDay: current.isDay
                )
            )
        }.resume()
    }

    private static func metNoWeatherCode(symbol: String?, cloudCoverage: Double?) -> Int {
        let value = symbol ?? ""
        if value.contains("thunder") { return 95 }
        if value.contains("snow") || value.contains("sleet") { return 73 }
        if value.contains("rain") { return 61 }
        if value.contains("fog") { return 45 }
        if value.contains("cloudy") && !value.contains("partly") { return 3 }
        if value.contains("partlycloudy") || value.contains("fair") { return 2 }
        if value.contains("clearsky") { return 0 }
        if (cloudCoverage ?? 0) > 70 { return 3 }
        if (cloudCoverage ?? 0) > 20 { return 2 }
        return 0
    }

    static func precipitationStart(for timestamp: Date?, source: WeatherSource) -> Date? {
        timestamp?.addingTimeInterval(source == .metNo ? 0 : -3600)
    }

    static func rainNotice(for hours: [ForecastHour]) -> RainNotice? {
        let horizon = Array(hours.prefix(24))
        guard let firstPossible = horizon.first(where: hasPossibleRainEvidence) else {
            return nil
        }

        let firstExpected = horizon.first(where: hasExpectedRainEvidence)
        let alertHour = firstExpected ?? firstPossible
        let expected = firstExpected != nil
        let timing = timingText(for: alertHour)
        let compactText = expected
            ? "Deszcz \(timing)"
            : "Możliwy deszcz \(timing)"
        let relevantHours = horizon.filter(hasPossibleRainEvidence)
        let peakProbability = relevantHours.compactMap(\.precipitationProbability).max()
        let totalRain = relevantHours.compactMap(\.precipitation).reduce(0, +)
        let lastPossible = relevantHours.last ?? firstPossible
        let hourRange = "\(rainTime(firstPossible.rainStart, fallback: firstPossible.shortTime))-\(rainTime(lastPossible.rainEnd, fallback: lastPossible.shortTime))"
        var details = ["\(expected ? "Opady" : "Możliwe opady") \(hourRange)"]
        if totalRain >= 0.1 {
            details.append(WeatherDisplay.rainfall(totalRain))
        }
        if let peakProbability {
            details.append("max \(peakProbability)%")
        }
        return RainNotice(
            compactText: compactText,
            detailText: details.joined(separator: " · ")
        )
    }

    private static func hasPossibleRainEvidence(_ hour: ForecastHour) -> Bool {
        hasExpectedRainEvidence(hour) || (hour.precipitationProbability ?? 0) >= 35
    }

    private static func hasExpectedRainEvidence(_ hour: ForecastHour) -> Bool {
        (hour.precipitation ?? 0) >= 0.1
            || (hour.precipitationProbability ?? 0) >= 60
            || rainCodes.contains(hour.weatherCode)
    }

    private static let rainCodes: Set<Int> = [
        51, 53, 55, 56, 57,
        61, 63, 65, 66, 67,
        80, 81, 82,
        95, 96, 99
    ]

    private static func timingText(for hour: ForecastHour) -> String {
        guard let date = hour.rainStart else {
            return "od \(hour.shortTime)"
        }
        let calendar = Calendar.autoupdatingCurrent
        if date <= Date(), (hour.rainEnd ?? date) > Date() { return "teraz" }
        let time = rainTime(date, fallback: hour.shortTime)
        if calendar.isDateInToday(date) {
            return "od \(time)"
        }
        if calendar.isDateInTomorrow(date) {
            return "jutro od \(time)"
        }
        return "od \(hour.shortTime)"
    }

    private static func rainTime(_ date: Date?, fallback: String) -> String {
        guard let date else { return fallback }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func selfTestFailures() -> [String] {
        var failures: [String] = []
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        if precipitationStart(for: date, source: .openMeteo) != date.addingTimeInterval(-3600)
            || precipitationStart(for: date, source: .icon) != date.addingTimeInterval(-3600)
            || precipitationStart(for: date, source: .metNo) != date {
            failures.append("przedziały godzinowe opadu różnią się o godzinę między dostawcami")
        }
        let empty = WeatherConditionsSection(weather: .loading(source: .openMeteo), hours: [], range: .fourHours, airQuality: nil)
        if empty.rainValue != "--" { failures.append("brak pomiaru opadu udaje zero") }
        if WeatherDisplay.symbol(for: 0, isDay: false) != "moon.stars.fill" {
            failures.append("nocna prognoza pokazuje słońce")
        }
        let unknownRain = ForecastHour(
            time: "12:00", date: date, temperature: 20, precipitationProbability: nil,
            precipitation: nil, windSpeed: 10, windGusts: nil, weatherCode: 0
        )
        for source in [WeatherSource.openMeteo, .icon, .metNo] {
            if !outlook(for: [unknownRain], source: source).contains("Brak danych o opadach") {
                failures.append("brak opadu/probability udaje prognozę bez deszczu")
            }
        }
        let nullableFixture = Data("""
        {"current":{"time":"2026-09-01T12:00","is_day":0,"temperature_2m":20,
        "apparent_temperature":null,"weather_code":2,"precipitation":null,
        "wind_speed_10m":10,"wind_gusts_10m":null},
        "hourly":{"time":["2026-09-01T13:00"],"is_day":[0],"temperature_2m":[19],
        "precipitation_probability":[null],"precipitation":[null],"weather_code":[2],
        "wind_speed_10m":[10],"wind_gusts_10m":[null]},"timezone":"Europe/Warsaw"}
        """.utf8)
        do {
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: nullableFixture)
            if decoded.current.precipitation != nil || decoded.hourly.precipitation[0] != nil
                || decoded.hourly.precipitation_probability[0] != nil || decoded.current.is_day != 0 {
                failures.append("dekoder zmienia brakujące dane lub tryb nocny")
            }
        } catch {
            failures.append("brak pomiaru opcjonalnego blokuje całą prognozę")
        }
        return failures
    }

    static func outlook(for hours: [ForecastHour], source: WeatherSource) -> String {
        guard !hours.isEmpty else { return "Brak prognozy godzinowej." }
        if let notice = rainNotice(for: hours) {
            return notice.detailText
        }
        let low = hours.map(\.temperature).min() ?? 0
        let high = hours.map(\.temperature).max() ?? 0
        let wind = hours.map(\.windSpeed).max() ?? 0
        let rainText: String
        if source == .metNo || hours.allSatisfy({ $0.precipitationProbability == nil }) {
            if let precipitation = hours.compactMap(\.precipitation).max() {
                rainText = precipitation >= 1
                    ? "Opad do \(WeatherDisplay.rainfall(precipitation))"
                    : "Bez istotnego opadu"
            } else {
                rainText = "Brak danych o opadach"
            }
        } else {
            let precipitation = hours.compactMap(\.precipitationProbability).max() ?? 0
            if precipitation >= 60 {
                rainText = "Deszcz do \(precipitation)%"
            } else if precipitation >= 30 {
                rainText = "Możliwy deszcz do \(precipitation)%"
            } else {
                rainText = "Raczej bez deszczu"
            }
        }
        let temperatureText =
            " · \(Int(low.rounded()))-\(Int(high.rounded()))°C"
        let windText = wind >= 30
            ? " · Wiatr do \(Int(wind.rounded())) km/h"
            : ""
        return rainText + temperatureText + windText
    }
}

private final class DeviceLocationProvider: NSObject, CLLocationManagerDelegate {
    var didLocate: ((CLLocation) -> Void)?
    var didFail: (() -> Void)?
    var didChangeAuthorization: ((Bool) -> Void)?
    private let manager = CLLocationManager()
    private var timeoutWorkItem: DispatchWorkItem?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var isAuthorized: Bool {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return true
        default:
            return false
        }
    }

    var canRequestAuthorization: Bool {
        manager.authorizationStatus == .notDetermined
    }

    func requestAuthorization() {
        if canRequestAuthorization {
            manager.requestWhenInUseAuthorization()
        } else {
            didChangeAuthorization?(isAuthorized)
        }
    }

    func request() {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            beginLocationRequest()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            finishWithFailure()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        didChangeAuthorization?(isAuthorized)
        if isAuthorized {
            beginLocationRequest()
        } else if manager.authorizationStatus != .notDetermined {
            finishWithFailure()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finishWithFailure()
            return
        }
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        didLocate?(location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finishWithFailure()
    }

    private func beginLocationRequest() {
        scheduleTimeout()
        manager.requestLocation()
    }

    private func scheduleTimeout() {
        timeoutWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.finishWithFailure()
        }
        timeoutWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: item)
    }

    private func finishWithFailure() {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        didFail?()
    }
}

private final class PulseModel: ObservableObject {
    @Published private(set) var network = NetworkState.initial
    @Published private(set) var wifi = WiFiState.initial
    @Published private(set) var wifiNetworks: [WiFiNetworkOption] = []
    @Published private(set) var wifiScanInProgress = false
    @Published private(set) var wifiNeedsLocationAccess = false
    @Published private(set) var wifiAwaitingLocationAccess = false
    @Published private(set) var wifiConnectingName: String?
    @Published private(set) var wifiConnectionError: String?
    @Published var wifiPasswordRequest: WiFiNetworkOption?
    @Published private(set) var wifiPasswordCandidate: WiFiNetworkOption?
    @Published private(set) var personalHotspotName = PersonalHotspotStore.current()
    @Published private(set) var system = SystemState.initial
    @Published private(set) var connectionCost = ConnectionCost.loading
    @Published private(set) var trafficHistory = TrafficHistoryStore.current(persisting: RuntimeMode.recordsMeasurements)
    @Published private(set) var trafficRateHistory = TrafficRateHistoryStore.current(persisting: RuntimeMode.recordsMeasurements)
    @Published private(set) var rateUnit = RateDisplayUnit.current()
    @Published private(set) var weather: WeatherState
    @Published private(set) var weatherSource: WeatherSource
    @Published private(set) var airQuality: AirQualitySnapshot?
    @Published private(set) var airQualityLoading = false
    @Published var weatherDetailsShown = false
    @Published var trafficDetailsShown = false
    @Published var wifiDetailsShown = false
    @Published var systemDetailsShown = false
    @Published var processSort = ProcessSort.cpu
    @Published var hotspotDetailsShown = false
    @Published var sleepPermissionPromptShown = false
    @Published private(set) var sleep = SleepState.loading
    @Published private(set) var vpn = VPNState.loading
    @Published private(set) var launchAtLogin = false
    @Published private(set) var loginNeedsApproval = false
    @Published var banner: MessageBanner?
    @Published private(set) var isWorking = false

    private var priorCounter: InterfaceCounter?
    private var traceCounters: [Int: InterfaceCounter] = [:]
    private var pendingTrace: [TrafficChartSample] = []
    private var needsNetworkMetadata = true
    private var priorCPUCounter: CPUCounter?
    private var priorCoreCounters: [CPUCounter]?
    private var detailedRateStartedAt: Date?
    private var detailedRateDownloadBytes: UInt64 = 0
    private var detailedRateUploadBytes: UInt64 = 0
    private var timer: Timer?
    private var secondsSinceVPNRefresh = 0
    private var lastWeatherAttempt = Date.distantPast
    private var secondsSinceProcessRefresh = 0
    private var secondsSinceWiFiRefresh = 0
    private var secondsSinceSystemRefresh = 0
    private var panelVisible = false
    var showsDashboard: Bool {
        !weatherDetailsShown && !trafficDetailsShown && !wifiDetailsShown &&
            !systemDetailsShown && !hotspotDetailsShown && !sleepPermissionPromptShown
    }
    private var needsLiveTrace: Bool { panelVisible && showsDashboard }
    fileprivate var shouldPollProcesses: Bool { panelVisible && systemDetailsShown }
    private var wifiRefreshInProgress = false
    private var processRefreshInProgress = false
    private var processRefreshGeneration = 0
    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "app.szlauch.macos.path")
    private let locationProvider = DeviceLocationProvider()
    private var activeGeocodingRequest: AnyObject?
    private var resolvedDevicePlace: WeatherPlace?
    private var weatherRevision = 0
    private var pendingLocationRevision: Int?
    private var wifiAuthorizationFallback: DispatchWorkItem?

    init() {
        let source = WeatherSourceStore.current()
        weatherSource = source
        weather = .loading(source: source)
    }

    static func navigationSelfTestFailures() -> [String] {
        var failures: [String] = []
        let trafficModel = PulseModel()
        trafficModel.trafficDetailsShown = true
        trafficModel.returnFromPassiveDetailTap()
        if trafficModel.trafficDetailsShown {
            failures.append("pasywne kliknięcie nie zamyka szczegółów transferu")
        }

        let systemModel = PulseModel()
        systemModel.systemDetailsShown = true
        systemModel.returnFromPassiveDetailTap()
        if systemModel.systemDetailsShown {
            failures.append("pasywne kliknięcie nie zamyka szczegółów systemu")
        }

        let weatherModel = PulseModel()
        weatherModel.weatherDetailsShown = true
        weatherModel.returnFromPassiveDetailTap()
        if !weatherModel.weatherDetailsShown {
            failures.append("pasywne kliknięcie nie może zamknąć pogody")
        }
        return failures
    }

    func start() {
        configureLocationProvider()
        monitorConnectionCost()
        refreshWiFi()
        sampleNetwork()
        if WeatherPlaceStore.deviceLocation() != nil || locationProvider.isAuthorized {
            useDeviceLocation()
        } else {
            weather = .needsLocation
        }
        refreshLaunchAtLogin()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.sampleNetwork()
            self.secondsSinceWiFiRefresh += 1
            let wifiInterval = self.panelVisible ? 5 : 30
            if self.secondsSinceWiFiRefresh >= wifiInterval {
                self.secondsSinceWiFiRefresh = 0
                self.refreshWiFi()
            }
            if self.panelVisible {
                self.secondsSinceSystemRefresh += 1
                if self.secondsSinceSystemRefresh >= 2 {
                    self.secondsSinceSystemRefresh = 0
                    self.sampleSystem()
                }
            }
            if self.shouldPollProcesses {
                self.secondsSinceProcessRefresh += 1
                if self.secondsSinceProcessRefresh >= 5 {
                    self.secondsSinceProcessRefresh = 0
                    self.refreshProcessDetails()
                }
            }
            if self.panelVisible {
                self.secondsSinceVPNRefresh += 1
                if self.secondsSinceVPNRefresh >= 5 {
                    self.secondsSinceVPNRefresh = 0
                    self.refreshVPN()
                }
            }
            self.refreshWeatherIfNeeded()
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    deinit {
        timer?.invalidate()
        pathMonitor.cancel()
    }

    func panelDidOpen() {
        panelVisible = true
        secondsSinceWiFiRefresh = 0
        secondsSinceSystemRefresh = 0
        secondsSinceVPNRefresh = 0
        refreshWiFi()
        needsNetworkMetadata = true
        sampleSystem()
        refreshSleep()
        refreshVPN()
        refreshLaunchAtLogin()
        if systemDetailsShown { refreshProcessDetails() }
        refreshWeatherIfNeeded()
    }

    func openSystemDetails(sort: ProcessSort) {
        processSort = sort
        if !systemDetailsShown { toggleSystemDetails() }
    }

    func dismissBanner() {
        banner = nil
    }

    func panelDidClose() {
        panelVisible = false
        traceCounters.removeAll()
        pendingTrace.removeAll()
        processRefreshGeneration += 1
        secondsSinceProcessRefresh = 0
    }

    func toggleWeatherDetails() {
        weatherDetailsShown.toggle()
        if weatherDetailsShown {
            sleepPermissionPromptShown = false
            trafficDetailsShown = false
            wifiDetailsShown = false
            systemDetailsShown = false
            hotspotDetailsShown = false
        }
    }

    func toggleTrafficDetails() {
        trafficDetailsShown.toggle()
        if trafficDetailsShown {
            sleepPermissionPromptShown = false
            weatherDetailsShown = false
            wifiDetailsShown = false
            systemDetailsShown = false
            hotspotDetailsShown = false
        }
    }

    func toggleWiFiDetails() {
        wifiDetailsShown.toggle()
        if wifiDetailsShown {
            sleepPermissionPromptShown = false
            weatherDetailsShown = false
            trafficDetailsShown = false
            systemDetailsShown = false
            hotspotDetailsShown = false
            wifiPasswordRequest = nil
            wifiConnectionError = nil
            prepareWiFiNetworks()
        } else {
            wifiPasswordRequest = nil
            wifiConnectionError = nil
            wifiAwaitingLocationAccess = false
            wifiAuthorizationFallback?.cancel()
            wifiAuthorizationFallback = nil
        }
    }

    func toggleSystemDetails() {
        systemDetailsShown.toggle()
        if systemDetailsShown {
            sleepPermissionPromptShown = false
            weatherDetailsShown = false
            trafficDetailsShown = false
            wifiDetailsShown = false
            hotspotDetailsShown = false
            secondsSinceProcessRefresh = 0
            refreshProcessDetails()
        }
    }

    func toggleHotspotDetails() {
        hotspotDetailsShown.toggle()
        if hotspotDetailsShown {
            sleepPermissionPromptShown = false
            weatherDetailsShown = false
            trafficDetailsShown = false
            wifiDetailsShown = false
            systemDetailsShown = false
        }
    }

    func returnFromPassiveDetailTap() {
        guard !weatherDetailsShown,
              trafficDetailsShown || wifiDetailsShown || systemDetailsShown || hotspotDetailsShown || sleepPermissionPromptShown else {
            return
        }
        trafficDetailsShown = false
        systemDetailsShown = false
        hotspotDetailsShown = false
        sleepPermissionPromptShown = false
        banner = nil
        if wifiDetailsShown {
            wifiDetailsShown = false
            wifiPasswordRequest = nil
            wifiConnectionError = nil
            wifiAwaitingLocationAccess = false
            wifiAuthorizationFallback?.cancel()
            wifiAuthorizationFallback = nil
        }
    }

    func scanWiFiNetworks() {
        guard !wifiScanInProgress else { return }
        wifiScanInProgress = true
        wifiConnectionError = nil
        DispatchQueue.global(qos: .utility).async {
            let result: Result<WiFiScanResult, Error>
            do {
                result = .success(try WiFiProbe.networks())
            } catch {
                result = .failure(error)
            }
            DispatchQueue.main.async {
                self.wifiScanInProgress = false
                switch result {
                case .success(let scan):
                    self.wifiNetworks = scan.networks
                    self.wifiNeedsLocationAccess = scan.namesAreRestricted
                    if !scan.namesAreRestricted {
                        self.wifiAwaitingLocationAccess = false
                    }
                    if scan.namesAreRestricted,
                       self.wifiDetailsShown,
                       self.locationProvider.canRequestAuthorization {
                        self.wifiAwaitingLocationAccess = true
                        self.locationProvider.requestAuthorization()
                        self.scheduleWiFiAuthorizationFallback()
                    }
                case .failure:
                    self.wifiAwaitingLocationAccess = false
                    self.wifiConnectionError = "Nie udało się wyszukać sieci."
                }
            }
        }
    }

    private func prepareWiFiNetworks() {
        wifiNeedsLocationAccess = false
        if locationProvider.isAuthorized {
            scanWiFiNetworks()
        } else if locationProvider.canRequestAuthorization {
            wifiAwaitingLocationAccess = true
            locationProvider.requestAuthorization()
            scheduleWiFiAuthorizationFallback()
        } else {
            wifiNeedsLocationAccess = true
        }
    }

    func openWiFiLocationSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func openWiFiSettings() {
        WiFiSettingsDestination.open()
    }

    private func scheduleWiFiAuthorizationFallback() {
        wifiAuthorizationFallback?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self,
                  self.wifiDetailsShown,
                  self.wifiAwaitingLocationAccess,
                  !self.locationProvider.isAuthorized else {
                return
            }
            self.wifiAwaitingLocationAccess = false
            self.wifiNeedsLocationAccess = true
        }
        wifiAuthorizationFallback = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: item)
    }

    func connectWiFi(_ option: WiFiNetworkOption, password: String? = nil) {
        guard !RuntimeMode.isPreview, wifiConnectingName == nil else { return }
        if WiFiProbe.isConnected(wifi, to: option.name) {
            wifiPasswordRequest = nil
            wifiPasswordCandidate = nil
            wifiConnectionError = nil
            return
        }
        wifiConnectingName = option.name
        wifiConnectionError = nil
        wifiPasswordCandidate = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result: WiFiJoinResult
            if password == nil, case .success = WiFiProbe.connectSavedNetwork(named: option.name) {
                result = .success
            } else {
                result = WiFiProbe.connect(to: option, password: password)
            }
            let currentWiFi = WiFiProbe.capture()
            DispatchQueue.main.async {
                self.wifiConnectingName = nil
                self.wifi = currentWiFi
                if WiFiProbe.isConnected(currentWiFi, to: option.name) {
                    self.wifiConnectionError = nil
                    self.completeWiFiConnection()
                    return
                }
                guard self.wifiDetailsShown else { return }
                switch result {
                case .success:
                    self.wifiConnectionError = "Połączenie się zmieniło. Odśwież listę sieci."
                case .credentialsRequired:
                    self.wifiPasswordRequest = option
                    if password != nil { self.wifiConnectionError = "Sieć odrzuciła hasło. Sprawdź je i spróbuj ponownie." }
                case .failure(let text):
                    self.wifiConnectionError = text
                    self.wifiPasswordCandidate = option.secured ? option : nil
                }
            }
        }
    }

    func requestWiFiPassword(_ option: WiFiNetworkOption) {
        guard !WiFiProbe.isConnected(wifi, to: option.name) else { return }
        wifiPasswordRequest = option
        wifiPasswordCandidate = nil
        wifiConnectionError = nil
    }

    func setPersonalHotspotName(_ rawName: String) {
        personalHotspotName = PersonalHotspotStore.normalizedName(rawName)
        if !RuntimeMode.isPreview { PersonalHotspotStore.set(personalHotspotName) }
        wifiConnectionError = nil
    }

    func connectPersonalHotspot() {
        guard !RuntimeMode.isPreview else { return }
        guard let hotspotName = personalHotspotName, wifiConnectingName == nil else { return }
        wifiConnectingName = hotspotName
        wifiPasswordRequest = nil
        wifiConnectionError = nil

        DispatchQueue.global(qos: .userInitiated).async {
            let savedConnection = WiFiProbe.connectSavedNetwork(named: hotspotName)
            if case .success = savedConnection {
                DispatchQueue.main.async {
                    self.completeWiFiConnection()
                }
                return
            }

            let option = try? WiFiProbe.networks(named: hotspotName, includeHidden: true)
                .networks
                .first(where: { $0.name == hotspotName })

            DispatchQueue.main.async {
                self.wifiConnectingName = nil
                if let option {
                    self.connectWiFi(option)
                } else {
                    self.wifiConnectionError =
                        "Telefon nie udostępnia teraz hotspotu. Włącz Hotspot osobisty na telefonie i spróbuj ponownie."
                }
            }
        }
    }

    private func completeWiFiConnection() {
        wifiPasswordCandidate = nil
        wifiConnectionError = nil
        wifiConnectingName = nil
        wifiPasswordRequest = nil
        wifiDetailsShown = false
        refreshWiFi()
        needsNetworkMetadata = true
    }

    func refreshSleep() {
        if CommandLine.arguments.contains("--preview-sleep-unconfigured") {
            sleep = SleepState(mode: .disabled, configured: false)
            return
        }
        DispatchQueue.global(qos: .utility).async {
            let state = SleepService.readState()
            DispatchQueue.main.async {
                self.sleep = state
            }
        }
    }

    func toggleSleep() {
        guard !RuntimeMode.isPreview, !isWorking, sleep.configured else { return }
        let newValue = !sleep.mode.isPreventingSleep
        isWorking = true
        banner = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result = SleepService.setPrevention(newValue)
            let current = SleepService.readState()
            DispatchQueue.main.async {
                self.sleep = current
                self.isWorking = false
                switch result {
                case .success:
                    self.banner = nil
                case .cancelled:
                    self.banner = nil
                case .failure(let text):
                    self.banner = MessageBanner(kind: .error, text: text)
                }
            }
        }
    }

    func requestSleepConfiguration() {
        guard !isWorking else { return }
        banner = nil
        sleepPermissionPromptShown = true
    }

    func cancelSleepConfiguration() {
        banner = nil
        sleepPermissionPromptShown = false
    }

    func confirmSleepConfiguration() {
        sleepPermissionPromptShown = false
        configureSleep()
    }

    private func configureSleep() {
        guard !RuntimeMode.isPreview, !isWorking else { return }
        isWorking = true
        banner = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result = SleepService.installPermission()
            let current = SleepService.readState()
            DispatchQueue.main.async {
                self.sleep = current
                self.isWorking = false
                switch result {
                case .success:
                    self.banner = nil
                case .cancelled:
                    self.banner = nil
                case .failure(let text):
                    self.banner = MessageBanner(kind: .error, text: text)
                }
            }
        }
    }

    func removeSleepConfiguration() {
        guard !RuntimeMode.isPreview, !isWorking, sleep.configured else { return }
        isWorking = true
        banner = nil
        sleepPermissionPromptShown = false
        DispatchQueue.global(qos: .userInitiated).async {
            let result = SleepService.removePermission()
            let current = SleepService.readState()
            DispatchQueue.main.async {
                self.sleep = current
                self.isWorking = false
                switch result {
                case .success, .cancelled:
                    self.banner = nil
                case .failure(let text):
                    self.banner = MessageBanner(kind: .error, text: text)
                }
            }
        }
    }

    func refreshVPN() {
        DispatchQueue.global(qos: .utility).async {
            let state = VPNService.readState()
            DispatchQueue.main.async {
                self.vpn = state
            }
        }
    }

    func toggleVPN() {
        guard !RuntimeMode.isPreview, !isWorking, vpn.mode.isToggleable else { return }
        let newValue = !vpn.mode.isActive
        let serviceID = vpn.serviceID
        isWorking = true
        banner = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let result = VPNService.setConnected(newValue, serviceID: serviceID)
            let current = VPNService.readState()
            DispatchQueue.main.async {
                self.vpn = current
                self.isWorking = false
                switch result {
                case .success:
                    self.banner = nil
                case .cancelled:
                    self.banner = nil
                case .failure(let text):
                    self.banner = MessageBanner(kind: .error, text: text)
                }
            }
        }
    }

    func resetHotspotHistory() {
        guard RuntimeMode.recordsMeasurements else { return }
        trafficHistory = TrafficHistoryStore.clearHotspot(in: trafficHistory)
    }

    func setRateUnit(_ unit: RateDisplayUnit) {
        guard rateUnit != unit else { return }
        rateUnit = unit
        guard !RuntimeMode.isPreview else { return }
        UserDefaults.standard.set(unit.rawValue, forKey: RateDisplayUnit.storageKey)
    }

    func useDeviceLocation() {
        let revision = beginWeatherIntent(needsLocation: true)
        if let devicePlace = WeatherPlaceStore.deviceLocation() {
            if weather.mode != .ready || weather.place?.usesDeviceLocation != true {
                weather = .loading(source: weatherSource, place: devicePlace)
            }
            fetchWeather(for: devicePlace, revision: revision)
        } else {
            weather = .loading(source: weatherSource)
        }
        locationProvider.request()
    }

    func searchWeather(_ query: String) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            useDeviceLocation()
            return
        }
        let revision = beginWeatherIntent()
        weather = .loading(source: weatherSource)
        WeatherService.findPlace(named: text) { [weak self] place in
            guard let self else { return }
            DispatchQueue.main.async {
                guard self.weatherRevision == revision else { return }
                guard let place else {
                    self.weather = WeatherState(
                        mode: .notFound,
                        place: nil,
                        temperature: nil,
                        apparentTemperature: nil,
                        weatherCode: nil,
                        windSpeed: nil,
                        windGusts: nil,
                        precipitation: nil,
                        hours: [],
                        outlook: "Nie znalazłem tej miejscowości",
                        source: self.weatherSource
                    )
                    return
                }
                self.fetchWeather(for: place, revision: revision)
            }
        }
    }

    private func refreshWeatherIfNeeded(now: Date = Date()) {
        guard weather.place != nil,
              now.timeIntervalSince(lastWeatherAttempt) >= 900 else { return }
        refreshWeather()
    }

    func refreshWeather() {
        if weather.place?.usesDeviceLocation == true {
            useDeviceLocation()
        } else if let place = weather.place {
            let revision = beginWeatherIntent()
            fetchWeather(for: place, revision: revision)
        } else {
            useDeviceLocation()
        }
    }

    func selectWeatherSource(_ source: WeatherSource) {
        weatherSource = source
        if !RuntimeMode.isPreview { WeatherSourceStore.set(source) }
        refreshWeather()
    }

    func openWeatherApp() {
        let url = URL(fileURLWithPath: "/System/Applications/Weather.app")
        NSWorkspace.shared.openApplication(
            at: url,
            configuration: NSWorkspace.OpenConfiguration(),
            completionHandler: nil
        )
    }

    func refreshLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        loginNeedsApproval = status == .requiresApproval
    }

    func toggleLaunchAtLogin() {
        guard !RuntimeMode.isPreview else { return }
        banner = nil
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                guard !isRunningFromReadOnlyVolume else {
                    banner = MessageBanner(
                        kind: .error,
                        text: "Najpierw przenieś Szlauch do Applications."
                    )
                    return
                }
                try SMAppService.mainApp.register()
            }
            refreshLaunchAtLogin()
        } catch {
            banner = MessageBanner(kind: .error, text: "Nie udało się zmienić startu przy logowaniu.")
            refreshLaunchAtLogin()
        }
    }

    private var isRunningFromReadOnlyVolume: Bool {
        let values = try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey])
        return values?.volumeIsReadOnly == true
    }

    private func scheduleTraceReadings(after baseline: InterfaceCounter) {
        guard needsLiveTrace else {
            traceCounters.removeAll()
            return
        }
        // Batch four extra points into the next UI tick. Do not refresh metadata or write history here.
        for offset in 1...4 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(offset) / 5) { [weak self] in
                guard let self, self.needsLiveTrace, self.priorCounter?.timestamp == baseline.timestamp,
                      let reading = NetworkProbe.captureTrace(reusing: baseline) else { return }
                if let previous = self.traceCounters.updateValue(reading, forKey: offset),
                   let sample = TrafficChartSample.rate(from: previous, to: reading) {
                    self.pendingTrace.append(sample)
                }
            }
        }
    }

    private func sampleNetwork() {
        guard let counter = NetworkProbe.capture(
            reusing: priorCounter,
            refreshMetadata: needsNetworkMetadata
        ) else {
            network = NetworkState(
                interfaceName: "—",
                monitoredInterfaces: [],
                displayName: "Brak połączenia",
                address: "—",
                instantUpload: 0,
                instantDownload: 0,
                recentRates: [],
                isConnected: false
            )
            priorCounter = nil
            traceCounters.removeAll()
            pendingTrace.removeAll()
            resetDetailedRateSample()
            return
        }

        needsNetworkMetadata = false
        var upload = 0.0
        var download = 0.0
        var uploadBytes: UInt64 = 0
        var downloadBytes: UInt64 = 0
        var routeTotals: [TrafficRoute: TrafficTotals] = [:]
        if let prior = priorCounter {
            let seconds = max(counter.timestamp.timeIntervalSince(prior.timestamp), 0.1)
            for (interfaceName, current) in counter.monitoredCounters {
                guard let previous = prior.monitoredCounters[interfaceName],
                      previous.interfaceIndex == current.interfaceIndex else { continue }
                let route = trafficRoute(for: interfaceName, primaryInterface: counter.name)
                let interfaceDownload = counterDelta(current.incomingBytes, after: previous.incomingBytes)
                let interfaceUpload = counterDelta(current.outgoingBytes, after: previous.outgoingBytes)
                routeTotals[route, default: TrafficTotals()].add(
                    download: interfaceDownload,
                    upload: interfaceUpload
                )
                downloadBytes += interfaceDownload
                uploadBytes += interfaceUpload
            }
            download = Double(downloadBytes) / seconds
            upload = Double(uploadBytes) / seconds
        }
        let elapsed = priorCounter.map { counter.timestamp.timeIntervalSince($0.timestamp) } ?? 0
        let recentRates: [TrafficChartSample]
        if elapsed > 0, elapsed <= TrafficChartSample.liveGap {
            recentRates = TrafficChartSample.liveSamples(
                after: network.recentRates, intermediate: pendingTrace,
                at: counter.timestamp, download: download, upload: upload
            )
        } else {
            // Counter deltas still belong in the totals, not in a one-second trace after wake.
            recentRates = []
            upload = 0
            download = 0
        }
        priorCounter = counter
        pendingTrace.removeAll(keepingCapacity: true)
        scheduleTraceReadings(after: counter)
        if RuntimeMode.recordsMeasurements {
            if downloadBytes > 0 || uploadBytes > 0 {
                trafficHistory = TrafficHistoryStore.record(
                    routeTotals,
                    in: trafficHistory,
                    now: counter.timestamp
                )
            }
            recordDetailedRateSample(
                downloadBytes: downloadBytes,
                uploadBytes: uploadBytes,
                timestamp: counter.timestamp
            )
        }

        network = NetworkState(
            interfaceName: counter.name,
            monitoredInterfaces: counter.monitoredCounters.keys.sorted(),
            displayName: counter.displayName,
            address: counter.address,
            instantUpload: upload,
            instantDownload: download,
            recentRates: recentRates,
            isConnected: true
        )
    }

    private func recordDetailedRateSample(
        downloadBytes: UInt64,
        uploadBytes: UInt64,
        timestamp: Date
    ) {
        if let start = detailedRateStartedAt,
           timestamp < start || timestamp.timeIntervalSince(start) > 2 * TrafficRateSample.interval {
            resetDetailedRateSample()
            detailedRateStartedAt = timestamp
            return
        }
        if detailedRateStartedAt == nil {
            detailedRateStartedAt = timestamp
        }
        detailedRateDownloadBytes += downloadBytes
        detailedRateUploadBytes += uploadBytes
        guard let startedAt = detailedRateStartedAt else { return }
        let elapsed = timestamp.timeIntervalSince(startedAt)
        guard elapsed >= TrafficRateSample.interval else { return }
        trafficRateHistory = TrafficRateHistoryStore.record(
            download: Double(detailedRateDownloadBytes) / elapsed,
            upload: Double(detailedRateUploadBytes) / elapsed,
            in: trafficRateHistory,
            now: timestamp
        )
        detailedRateStartedAt = timestamp
        detailedRateDownloadBytes = 0
        detailedRateUploadBytes = 0
    }

    private func resetDetailedRateSample() {
        detailedRateStartedAt = nil
        detailedRateDownloadBytes = 0
        detailedRateUploadBytes = 0
    }

    private func refreshWiFi() {
        guard !wifiRefreshInProgress else { return }
        wifiRefreshInProgress = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let state = WiFiProbe.capture()
            DispatchQueue.main.async {
                guard let self else { return }
                self.wifi = state
                if let requestedNetwork = self.wifiPasswordRequest,
                   state.connection == .connected,
                   WiFiIdentity.matches(state.networkName, requestedNetwork.name) {
                    self.wifiPasswordRequest = nil
                    self.wifiConnectionError = nil
                }
                self.wifiRefreshInProgress = false
            }
        }
    }

    var hotspotNameForEditing: String {
        personalHotspotName ?? PersonalHotspotStore.suggestion(
            wifi: wifi, primary: network.interfaceName, cost: connectionCost
        ) ?? ""
    }

    var activeTrafficRoute: TrafficRoute {
        if connectionCost.isMetered {
            return .hotspot
        }
        if wifi.connection == .connected, wifi.interfaceName == network.interfaceName {
            return .wifi
        }
        return .other
    }

    private func trafficRoute(for interfaceName: String, primaryInterface: String) -> TrafficRoute {
        if connectionCost.isMetered, interfaceName == primaryInterface {
            return .hotspot
        }
        if wifi.connection == .connected, wifi.interfaceName == interfaceName {
            return .wifi
        }
        return .other
    }

    private func sampleSystem() {
        if let counters = SystemProbe.cpuCounter() {
            var cpuUsage = system.cpuUsage
            if let prior = priorCPUCounter, let usage = counters.usage(since: prior) {
                cpuUsage = usage
            }
            priorCPUCounter = counters
            var coreUsages = system.coreUsages
            if let coreCounters = SystemProbe.coreCounters() {
                if let previous = priorCoreCounters, previous.count == coreCounters.count {
                    coreUsages = zip(previous, coreCounters).map { prior, current in
                        current.usage(since: prior) ?? 0
                    }
                }
                priorCoreCounters = coreCounters
            }
            if let memory = SystemProbe.memory() {
                system = SystemState(
                    cpuUsage: cpuUsage,
                    memoryUsed: memory.used,
                    memoryTotal: memory.total,
                    coreUsages: coreUsages,
                    cpuProcesses: system.cpuProcesses,
                    memoryProcesses: system.memoryProcesses
                )
            }
        }
    }

    private func refreshProcessDetails() {
        guard shouldPollProcesses, !processRefreshInProgress else { return }
        processRefreshInProgress = true
        let generation = processRefreshGeneration
        DispatchQueue.global(qos: .utility).async {
            let applications = SystemProbe.applicationUsage()
            DispatchQueue.main.async {
                self.processRefreshInProgress = false
                guard self.panelVisible, self.systemDetailsShown, generation == self.processRefreshGeneration else { return }
                self.system = SystemState(
                    cpuUsage: self.system.cpuUsage,
                    memoryUsed: self.system.memoryUsed,
                    memoryTotal: self.system.memoryTotal,
                    coreUsages: self.system.coreUsages,
                    cpuProcesses: applications.cpu,
                    memoryProcesses: applications.memory
                )
            }
        }
    }

    private func monitorConnectionCost() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let cost: ConnectionCost
            if path.status != .satisfied {
                cost = .offline
            } else if path.isExpensive {
                cost = .metered
            } else {
                cost = .standard
            }
            DispatchQueue.main.async {
                self?.connectionCost = cost
                self?.needsNetworkMetadata = true
                self?.refreshWiFi()
            }
        }
        pathMonitor.start(queue: pathQueue)
    }

    func prepareForTermination() {
        if RuntimeMode.recordsMeasurements {
            TrafficHistoryStore.persist(trafficHistory)
            TrafficRateHistoryStore.persist(trafficRateHistory)
        }
    }

    private func configureLocationProvider() {
        locationProvider.didChangeAuthorization = { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.wifiDetailsShown else { return }
                self.wifiAuthorizationFallback?.cancel()
                self.wifiAuthorizationFallback = nil
                self.wifiAwaitingLocationAccess = false
                if self.locationProvider.isAuthorized {
                    self.wifiNeedsLocationAccess = false
                    self.scanWiFiNetworks()
                } else if !self.locationProvider.canRequestAuthorization {
                    self.wifiNeedsLocationAccess = true
                }
            }
        }
        locationProvider.didLocate = { [weak self] location in
            guard let self else { return }
            guard let pendingRevision = self.pendingLocationRevision,
                  pendingRevision == self.weatherRevision else {
                return
            }
            let revision = self.beginWeatherIntent()
            let provisionalPlace = WeatherPlace(
                name: "Moja lokalizacja",
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                usesDeviceLocation: true
            )
            if self.weather.mode != .ready {
                self.weather = .loading(source: self.weatherSource, place: provisionalPlace)
            }
            self.fetchWeather(for: provisionalPlace, revision: revision)
            self.resolveLocationName(location) { name in
                DispatchQueue.main.async {
                    guard revision == self.weatherRevision else { return }
                    let place = WeatherPlace(
                        name: name,
                        latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude,
                        usesDeviceLocation: true
                    )
                    self.resolvedDevicePlace = place
                    if RuntimeMode.recordsMeasurements {
                        WeatherPlaceStore.setDeviceLocation(place)
                    }
                    self.weather = self.weather.resolvingDeviceName(place)
                    if self.wifiDetailsShown {
                        self.scanWiFiNetworks()
                    }
                }
            }
        }
        locationProvider.didFail = { [weak self] in
            DispatchQueue.main.async {
                guard let self,
                      let revision = self.pendingLocationRevision,
                      revision == self.weatherRevision else {
                    return
                }
                self.pendingLocationRevision = nil
                if self.weather.place?.usesDeviceLocation != true {
                    self.weather = .locationFailure(source: self.weatherSource)
                }
            }
        }
    }

    private func resolveLocationName(
        _ location: CLLocation,
        completion: @escaping (String) -> Void
    ) {
        if #available(macOS 26.0, *) {
            guard let request = MKReverseGeocodingRequest(location: location) else {
                completion("Moja lokalizacja")
                return
            }
            request.preferredLocale = Locale(identifier: "pl_PL")
            activeGeocodingRequest = request
            request.getMapItems { [weak self] mapItems, _ in
                self?.activeGeocodingRequest = nil
                completion(mapItems?.first?.addressRepresentations?.cityName ?? "Moja lokalizacja")
            }
        } else {
            resolveLegacyLocationName(location, completion: completion)
        }
    }

    @available(macOS, introduced: 10.8, deprecated: 26.0)
    private func resolveLegacyLocationName(
        _ location: CLLocation,
        completion: @escaping (String) -> Void
    ) {
        let geocoder = CLGeocoder()
        activeGeocodingRequest = geocoder
        geocoder.reverseGeocodeLocation(
            location,
            preferredLocale: Locale(identifier: "pl_PL")
        ) { [weak self] placemarks, _ in
            self?.activeGeocodingRequest = nil
            let placemark = placemarks?.first
            completion(
                placemark?.locality
                    ?? placemark?.subAdministrativeArea
                    ?? placemark?.administrativeArea
                    ?? "Moja lokalizacja"
            )
        }
    }

    private func beginWeatherIntent(needsLocation: Bool = false) -> Int {
        weatherRevision += 1
        resolvedDevicePlace = nil
        lastWeatherAttempt = Date()
        airQualityLoading = false
        pendingLocationRevision = needsLocation ? weatherRevision : nil
        airQuality = nil
        return weatherRevision
    }

    private func fetchWeather(for place: WeatherPlace, revision: Int) {
        let source = weatherSource
        WeatherService.fetch(
            for: place,
            source: source
        ) { [weak self] state in
            DispatchQueue.main.async {
                guard let self else { return }
                guard revision == self.weatherRevision else { return }
                if let state {
                    self.weather = state.resolvingDeviceName(self.resolvedDevicePlace)
                    self.fetchAirQuality(for: place, revision: revision)
                    return
                }
                let fallbackSource: WeatherSource = source == .openMeteo ? .metNo : .openMeteo
                self.fetchWeatherFallback(
                    for: place,
                    failedSource: source,
                    fallbackSource: fallbackSource,
                    revision: revision
                )
            }
        }
    }

    private func fetchWeatherFallback(
        for place: WeatherPlace,
        failedSource: WeatherSource,
        fallbackSource: WeatherSource,
        revision: Int
    ) {
        WeatherService.fetch(for: place, source: fallbackSource) { [weak self] state in
            DispatchQueue.main.async {
                guard let self, revision == self.weatherRevision else { return }
                guard var state else {
                    self.setWeatherFailure(for: self.resolvedDevicePlace ?? place, source: failedSource)
                    return
                }
                state.fallbackFrom = failedSource
                self.weather = state.resolvingDeviceName(self.resolvedDevicePlace)
                self.fetchAirQuality(for: place, revision: revision)
            }
        }
    }

    private func fetchAirQuality(for place: WeatherPlace, revision: Int) {
        airQualityLoading = true
        WeatherService.fetchAirQuality(for: place) { [weak self] snapshot in
            DispatchQueue.main.async {
                guard let self, revision == self.weatherRevision else { return }
                self.airQuality = snapshot
                self.airQualityLoading = false
            }
        }
    }

    private func setWeatherFailure(for place: WeatherPlace, source: WeatherSource) {
        airQualityLoading = false
        if weather.mode == .ready, weather.place?.latitude == place.latitude, weather.place?.longitude == place.longitude {
            weather.refreshFailed = true
            return
        }
        weather = WeatherState(
            mode: .failure,
            place: place,
            temperature: nil,
            apparentTemperature: nil,
            weatherCode: nil,
            windSpeed: nil,
            windGusts: nil,
            precipitation: nil,
            hours: [],
            outlook: "Nie udało się pobrać prognozy z \(source.label).",
            source: source
        )
    }

}

private enum RegressionTests {
    static func failures() -> [String] {
        var failures: [String] = []
        func check(_ value: @autoclosure () -> Bool, _ name: String) {
            if !value() { failures.append(name) }
        }
        check(!RuntimeMode.allowsPersistentMeasurements(arguments: ["Szlauch", "--self-test-navigation"]), "self-tests modify measurement history")
        check(!RuntimeMode.allowsPersistentMeasurements(arguments: ["Szlauch", "--snapshot", "/tmp"]), "snapshots modify measurement history")
        let font = NSFont.monospacedDigitSystemFont(ofSize: 8.1, weight: .semibold)
        for unit in RateDisplayUnit.allCases {
            for rate in [0.0, 1, 999, 1_000_000, 12_500_000, 125_000_000, 3_125_000_000, 125_000_000_000] {
                let value = RateFormatter.menu(rate, unit: unit)
                let width = (value as NSString).size(withAttributes: [.font: font]).width
                check(width <= RateStatusView.statusWidth - 2, "menu clips \(value): \(width) pt")
            }
        }
        check(RateFormatter.detailed(1_000_000, unit: .megabytes) == "1,00 MB/s", "decimal MB/s")
        check(RateFormatter.detailed(1_000_000, unit: .megabits) == "8,00 Mb/s", "decimal Mb/s")
        let epoch = Date(timeIntervalSince1970: 1_000)
        func reading(_ seconds: Double, _ value: UInt64, index: UInt32 = 1) -> InterfaceCounter {
            let link = LinkCounter(incomingBytes: value, outgoingBytes: value / 2, interfaceIndex: index)
            return InterfaceCounter(name: "en0", displayName: "Wi-Fi", address: "192.0.2.1",
                                    monitoredCounters: ["en0": link], timestamp: epoch.addingTimeInterval(seconds))
        }
        let before = reading(29.2, 1_000)
        let after = reading(30.2, 3_000)
        let trace = TrafficChartSample.rate(from: before, to: after)
        check(trace?.download == 2_000 && trace?.upload == 1_000, "rolling trace has wrong direction or duration")
        check(TrafficChartSample.rate(from: before, to: reading(30.2, 3_000, index: 2)) == nil, "changed link reused")
        check(TrafficChartSample.rate(from: before, to: reading(30.2, 500)) == nil, "counter reset plotted")
        check(TrafficChartSample.rate(from: before, to: reading(40, 3_000)) == nil, "sleep gap plotted")
        let rates = TrafficChartSample.liveSamples(
            after: [TrafficChartSample(timestamp: epoch, download: 9, upload: 3)],
            intermediate: [trace, trace].compactMap { $0 },
            at: epoch.addingTimeInterval(31), download: 7, upload: 5
        )
        check(rates.count == 2 && rates.first?.timestamp == after.timestamp && rates.last?.download == 7,
              "30 s chart retains expired or duplicate data")
        check(SystemProbe.applicationName(from: "/usr/bin/node") == "node", "non-app CPU processes omitted")
        check(SystemProbe.applicationName(from: "/Applications/Test.app/Contents/MacOS/Test") == "Test", "app grouping changed")
        let model = PulseModel()
        check(model.showsDashboard, "dashboard missing on launch")
        model.systemDetailsShown = true
        check(!model.showsDashboard, "dashboard covers detail")
        model.panelDidClose()
        check(!model.shouldPollProcesses, "hidden panel polls processes")
        model.banner = MessageBanner(kind: .error, text: "test")
        model.returnFromPassiveDetailTap()
        check(!model.systemDetailsShown && model.banner == nil, "passive return/dismiss")
        model.weatherDetailsShown = true
        model.returnFromPassiveDetailTap()
        check(model.weatherDetailsShown, "weather passive return is not exempt")
        model.weatherDetailsShown = false
        model.openSystemDetails(sort: .memory)
        check(model.systemDetailsShown && model.processSort == .memory, "RAM entry point selects CPU")
        model.toggleTrafficDetails()
        check(model.trafficDetailsShown && !model.systemDetailsShown, "detail routes overlap")
        model.sleepPermissionPromptShown = true
        model.trafficDetailsShown = false
        model.returnFromPassiveDetailTap()
        check(!model.sleepPermissionPromptShown, "permission return is stuck")
        let device = WeatherPlace(name: "Moja lokalizacja", latitude: 1, longitude: 2, usesDeviceLocation: true)
        var state = WeatherState(
            mode: .ready, place: device, temperature: 20, apparentTemperature: 20, weatherCode: 0,
            windSpeed: 0, windGusts: 0, precipitation: nil, hours: [
                ForecastHour(time: "12:00", date: Date().addingTimeInterval(3600), temperature: 20,
                             precipitationProbability: nil, precipitation: nil, windSpeed: 0, windGusts: 0, weatherCode: 0)
            ], outlook: "", source: .openMeteo
        )
        state.fetchedAt = Date()
        check(!state.isStale(), "fresh forecast is marked stale")
        check(state.isStale(now: Date().addingTimeInterval(1900)), "old forecast looks fresh after wake")
        let unknown = WeatherConditionsSection(weather: state, hours: state.hours, range: .fourHours, airQuality: nil)
        check(unknown.rainValue == "--", "unknown rainfall becomes zero")
        let resolved = WeatherPlace(name: "Test", latitude: 1, longitude: 2, usesDeviceLocation: true)
        let other = WeatherPlace(name: "Old", latitude: 3, longitude: 4, usesDeviceLocation: true)
        let manual = WeatherPlace(name: "Manual", latitude: 1, longitude: 2, usesDeviceLocation: false)
        let forecast = WeatherState.loading(source: .openMeteo, place: device)
        let renamed = forecast.resolvingDeviceName(resolved)
        check(renamed.place?.name == "Test", "resolved location discarded")
        check(renamed.resolvingDeviceName(other).place?.name == "Test", "geocoder renamed another location")
        check(WeatherState.loading(source: .icon, place: manual).resolvingDeviceName(resolved).place?.name == "Manual",
              "geocoder renamed manual search")
        let nameFirst = state.resolvingDeviceName(renamed.place)
        let forecastFirst = state.resolvingDeviceName(nil).resolvingDeviceName(resolved)
        check(nameFirst.place?.name == "Test" && forecastFirst.place?.name == "Test",
              "geocoding order affects the final forecast name")
        check(forecastFirst.fetchedAt == state.fetchedAt, "place renaming discards freshness")
        let prior = CPUCounter(active: 20, total: 40)
        check(CPUCounter(active: 25, total: 50).usage(since: prior) == 0.5, "invalid CPU ratio")
        check(CPUCounter(active: 1, total: 50).usage(since: prior) == nil, "CPU reset underflows")
        check(CPUCounter(active: 39, total: 50).usage(since: prior) == nil, "CPU exceeds 100%")
        return failures
    }
}

private func counterDelta(_ current: UInt64, after previous: UInt64) -> UInt64 {
    current >= previous ? current - previous : 0
}

private enum PanelMotion {
    static let navigation = Animation.timingCurve(0.22, 0.86, 0.24, 1.0, duration: 0.22)
    static let selection = Animation.easeOut(duration: 0.16)

    // Mode switches should dissolve calmly; the popover itself stays still.
    static let surfaceTransition = AnyTransition.opacity
}

private enum PanelLayout {
    static let width: CGFloat = 384
    static let height: CGFloat = 472
    static let detailViewportHeight: CGFloat = height - 64
    static let popoverSize = NSSize(width: width, height: height)
}

private struct SzlauchPanel: View {
    private enum AppearanceDragAxis {
        case colorIntensity
        case windowOpacity
    }

    @ObservedObject var model: PulseModel
    @AppStorage(PulseTheme.storageKey) private var selectedTheme = PulseTheme.defaultTheme.storedValue
    @AppStorage(PulseTheme.intensityStorageKey) private var selectedIntensity = PulseTheme.defaultIntensity
    @AppStorage(PulseTheme.opacityStorageKey) private var selectedOpacity = PulseTheme.defaultOpacity
    @State private var intensityDragOrigin: Double?
    @State private var opacityDragOrigin: Double?
    @State private var appearanceDragAxis: AppearanceDragAxis?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    var body: some View {
        if RuntimeMode.isSnapshot {
            mainPanel
                .environment(\.pulseTheme, theme)
                .environment(\.colorScheme, .dark)
                .background(theme.foundation)
        } else if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 8) {
                mainPanel
            }
            .environment(\.pulseTheme, theme)
            .environment(\.colorScheme, .dark)
            .background(PanelBackdrop(theme: theme))
            .background(WindowOpacityController(opacity: selectedOpacity).frame(width: 0, height: 0))
            .id(selectedTheme)
        } else {
            mainPanel
                .environment(\.pulseTheme, theme)
                .environment(\.colorScheme, .dark)
                .background(PanelBackdrop(theme: theme))
                .background(WindowOpacityController(opacity: selectedOpacity).frame(width: 0, height: 0))
                .id(selectedTheme)
        }
    }

    private var showsCompactDashboard: Bool { model.showsDashboard }

    private var mainPanel: some View {
        VStack(spacing: 0) {
            header
            ZStack(alignment: .top) {
                if showsCompactDashboard {
                    compactDashboard
                        .transition(.opacity)
                } else {
                    detailPanel
                        .transition(.opacity)
                }
            }
            .frame(height: PanelLayout.detailViewportHeight, alignment: .top)
            .clipped()
        }
        .instrumentGlass(radius: 20)
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [theme.inbound, theme.light.opacity(0.65), theme.inbound.opacity(0.85)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.75
                )
                .shadow(color: theme.inbound.opacity(0.55 * theme.intensity), radius: 5)
                .allowsHitTesting(false)
        }
        .padding(8)
        .frame(width: PanelLayout.width, height: PanelLayout.height, alignment: .top)
        .tint(theme.cta)
        .animation(reduceMotion || RuntimeMode.isSnapshot ? nil : PanelMotion.navigation, value: navigationKey)
        .overlay(alignment: .bottom) {
            if let banner = model.banner {
                BannerView(banner: banner, onDismiss: model.dismissBanner)
                    .padding(16)
            }
        }
        .transaction { transaction in
            if reduceMotion { transaction.animation = nil }
        }
    }

    private var navigationKey: Int {
        if model.weatherDetailsShown { return 1 }
        if model.trafficDetailsShown { return 2 }
        if model.systemDetailsShown { return 3 }
        if model.hotspotDetailsShown { return 4 }
        if model.wifiDetailsShown { return 5 }
        if model.sleepPermissionPromptShown { return 6 }
        return 0
    }

    private var compactDashboard: some View {
        VStack(spacing: 0) {
            WeatherSummary(model: model, expanded: false)
                .frame(height: 40)
            InstrumentDivider()
            compactDashboardNetworkSection
            InstrumentDivider()
            dashboardHotspot
            InstrumentDivider()
            systemMetrics
                .padding(.horizontal, 15)
                .frame(height: 39)
            InstrumentDivider()
            compactControlsContent
                .padding(.horizontal, 6)
                .frame(height: 64)
        }
        .frame(height: PanelLayout.detailViewportHeight)
    }

    private var detailContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.weatherDetailsShown {
                WeatherSummary(model: model, expanded: true)
            } else if model.trafficDetailsShown {
                DetailHeading(title: "Transfer", subtitle: "Cały Mac", onBack: model.toggleTrafficDetails)
                detailTransferReadouts
                TrafficDetails(model: model)
            } else if model.systemDetailsShown {
                DetailHeading(title: "System", subtitle: "CPU i pamięć", onBack: model.toggleSystemDetails)
                systemMetrics
                SystemDetails(model: model)
            } else if model.hotspotDetailsShown {
                DetailHeading(title: "Hotspot", subtitle: "Ostatnie 7 dni", onBack: model.toggleHotspotDetails)
                CompactHotspotRow(
                    history: model.trafficHistory,
                    connectionCost: model.connectionCost,
                    expanded: true,
                    onToggle: model.toggleHotspotDetails,
                    onReset: model.resetHotspotHistory
                )
            } else if model.wifiDetailsShown {
                networkSection
            } else if model.sleepPermissionPromptShown {
                DetailHeading(title: "Nie usypiaj", subtitle: "Jednorazowa konfiguracja", onBack: model.returnFromPassiveDetailTap)
                SleepPermissionPrompt(model: model)
            }
        }
        .padding(.horizontal, model.weatherDetailsShown || model.wifiDetailsShown ? 4 : 18)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var detailPanel: some View {
        if RuntimeMode.isSnapshot {
            detailContent
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: PanelLayout.detailViewportHeight, alignment: .top)
                .clipped()
        } else {
            ScrollView(.vertical) { detailContent }
                .frame(height: PanelLayout.detailViewportHeight, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(PanelMotion.navigation) {
                        model.returnFromPassiveDetailTap()
                    }
                }
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.cta)
                Text("Szlauch")
                    .font(BrandFonts.heading(24))
            }
                .foregroundStyle(Palette.ink)
                .contentShape(Rectangle())
                .gesture(appearanceGesture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Paleta Szlaucha")
                .help("Paleta: \(theme.variant.label). Kliknij: następna paleta. Przeciągnij: lewo/prawo kolor, góra/dół przezroczystość.")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    cycleTheme()
                }
            Spacer()
            if model.trafficDetailsShown || model.systemDetailsShown {
                analysisShortcut
            } else if showsCompactDashboard {
                let dateStyle = Date.FormatStyle.dateTime.locale(Locale(identifier: "pl_PL"))
                let date = Date.now.formatted(dateStyle.weekday(.wide).day().month(.wide))
                Text(date.prefix(1).uppercased() + date.dropFirst())
                    .font(.brand(size: 10.5, weight: .medium))
                    .foregroundStyle(Palette.ink.opacity(0.91))
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
                    .help("Transfer odświeżany co sekundę")
            } else {
                Text("Odczyt co 1 s")
                    .font(.brand(size: 10, weight: .medium))
                    .foregroundStyle(Palette.muted)
            }
            Menu {
                Toggle(
                    "Start przy logowaniu",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { _ in model.toggleLaunchAtLogin() }
                    )
                )
                if model.sleep.configured {
                    Button("Usuń zgodę na blokowanie uśpienia", role: .destructive) {
                        model.removeSleepConfiguration()
                    }
                    .disabled(model.isWorking || RuntimeMode.isPreview)
                }
                Divider()
                Button(role: .destructive) {
                    NSApp.terminate(nil)
                } label: {
                    Label("Zakończ Szlauch", systemImage: "power")
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 19, height: 19)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Opcje Szlaucha")
            .accessibilityLabel("Opcje Szlaucha")
            .snapshotFallback { Image(systemName: "gearshape").font(.system(size: 13)).foregroundStyle(Palette.ink) }
        }
        .padding(.horizontal, 18)
        .frame(height: 48)
        .overlay(alignment: .bottom) {
            if showsCompactDashboard { Rectangle().fill(Palette.line).frame(height: 0.65) }
        }
    }

    private var theme: PulseTheme {
        PulseTheme(storedValue: selectedTheme, intensity: selectedIntensity)
            ?? .defaultTheme.withIntensity(selectedIntensity)
    }

    private var appearanceGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !RuntimeMode.isPreview else { return }
                if intensityDragOrigin == nil {
                    intensityDragOrigin = theme.intensity
                    opacityDragOrigin = PulseTheme.clampedOpacity(selectedOpacity)
                }
                let translation = value.translation
                if appearanceDragAxis == nil {
                    let horizontal = abs(translation.width)
                    let vertical = abs(translation.height)
                    guard max(horizontal, vertical) > 5 else { return }
                    appearanceDragAxis = horizontal > vertical ? .colorIntensity : .windowOpacity
                }
                switch appearanceDragAxis {
                case .colorIntensity:
                    let origin = intensityDragOrigin ?? PulseTheme.defaultIntensity
                    selectedIntensity = PulseTheme.clampedIntensity(
                        origin + Double(translation.width / 150)
                    )
                case .windowOpacity:
                    let origin = opacityDragOrigin ?? PulseTheme.defaultOpacity
                    selectedOpacity = PulseTheme.clampedOpacity(
                        origin - Double(translation.height / 180)
                    )
                case .none:
                    break
                }
            }
            .onEnded { value in
                let translation = value.translation
                let moved = hypot(translation.width, translation.height) > 5
                let adjusted = appearanceDragAxis != nil
                intensityDragOrigin = nil
                opacityDragOrigin = nil
                appearanceDragAxis = nil
                if !moved && !adjusted {
                    cycleTheme()
                }
            }
    }

    private func cycleTheme() {
        guard !RuntimeMode.isPreview else { return }
        withAnimation(PanelMotion.navigation) {
            selectedTheme = theme.cycled().storedValue
        }
    }

    private var networkSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    model.openWiFiSettings()
                } label: {
                    Image(systemName: model.wifi.symbolName)
                        .font(.brand(size: 13, weight: .semibold))
                        .foregroundStyle(model.wifi.isWeak ? Palette.warning : Palette.strong)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Otwórz ustawienia Wi-Fi")
                .accessibilityLabel("Otwórz ustawienia Wi-Fi")
                Text("Wi-Fi")
                    .font(.brand(size: 13).weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text(wifiSubtitle)
                    .font(.brand(size: 10))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                Spacer()
                Button {
                    withAnimation(PanelMotion.navigation) {
                        model.toggleWiFiDetails()
                    }
                } label: {
                    InlineNavigationLabel(title: "WRÓĆ", backwards: true)
                }
                .buttonStyle(InlineActionButtonStyle())
            }

            WiFiNetworkPicker(model: model)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var detailTransferReadouts: some View {
        HStack(spacing: 8) {
            CompactRateReadout(
                label: "Pobieranie",
                symbol: "arrow.down",
                value: RateFormatter.detailed(model.network.instantDownload, unit: model.rateUnit),
                color: Palette.inbound
            )
            Rectangle()
                .fill(Palette.line)
                .frame(width: 1, height: 35)
            CompactRateReadout(
                label: "Wysyłanie",
                symbol: "arrow.up",
                value: RateFormatter.detailed(model.network.instantUpload, unit: model.rateUnit),
                color: Palette.outbound
            )
        }
    }

    private var compactDashboardNetworkSection: some View {
        let network = model.network
        let download = RateFormatter.detailed(network.instantDownload, unit: model.rateUnit)
        let upload = RateFormatter.detailed(network.instantUpload, unit: model.rateUnit)
        let end = network.recentRates.last?.timestamp ?? Date.now
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: model.openWiFiSettings) {
                    Image(systemName: model.wifi.symbolName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(model.wifi.isWeak ? Palette.warning : Palette.strong)
                        .frame(width: 19, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Otwórz ustawienia Wi-Fi")
                .accessibilityLabel("Otwórz ustawienia Wi-Fi")

                Button(action: model.toggleWiFiDetails) {
                    HStack(spacing: 7) {
                        Text("Wi-Fi").font(.brand(size: 12, weight: .bold)).foregroundStyle(Palette.ink)
                        Text(wifiSubtitle).font(.brand(size: 11)).foregroundStyle(Palette.ink.opacity(0.9))
                            .lineLimit(1).truncationMode(.middle)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Palette.strong)
                    }
                    .frame(height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sieci Wi-Fi, \(wifiSubtitle)")
                .help("Wybierz sieć Wi-Fi lub hotspot")
                Spacer(minLength: 4)
                Text(network.isConnected ? "Cały Mac" : "Brak łącza")
                    .font(.brand(size: 11, weight: .medium))
                    .foregroundStyle(network.isConnected ? Palette.strong : Palette.muted)
                    .fixedSize()
                    .help("Interfejsy: \(transferSourceSubtitle)")
            }
            .frame(height: 32)

            Button(action: model.toggleTrafficDetails) {
                VStack(spacing: 4) {
                    HStack(spacing: 10) {
                        DashboardRate(value: download, symbol: "arrow.down", color: Palette.inbound)
                        DashboardRate(value: upload, symbol: "arrow.up", color: Palette.outbound)
                    }
                    .frame(height: 46)
                    TransferChart(
                        samples: network.recentRates,
                        start: end.addingTimeInterval(-TrafficChartSample.liveDuration),
                        end: end, unit: model.rateUnit, live: true
                    )
                }
                .padding(.bottom, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Historia transferu i jednostki · \(transferSourceSubtitle)")
            .accessibilityLabel("Transfer całego Maca. Pobieranie \(download), wysyłanie \(upload).")
            .accessibilityHint("Otwiera wykres i wybór jednostek.")
        }
        .padding(.horizontal, 14)
    }

    private var wifiSubtitle: String {
        switch model.wifi.connection {
        case .loading: return "sprawdzam"
        case .unavailable: return "niedostępne"
        case .poweredOff: return "wyłączone"
        case .disconnected: return "niepołączone"
        case .connected: return model.wifi.networkName ?? "połączono"
        }
    }

    private var transferSourceSubtitle: String {
        guard !model.network.monitoredInterfaces.isEmpty else { return "brak łącza" }
        return model.network.monitoredInterfaces.joined(separator: " + ")
    }

    private var memoryUsage: Double {
        guard model.system.memoryTotal > 0 else { return 0 }
        return Double(model.system.memoryUsed) / Double(model.system.memoryTotal)
    }

    private var systemMetrics: some View {
        HStack(spacing: showsCompactDashboard ? 12 : 20) {
            systemMetric(.cpu, progress: model.system.cpuUsage)
            if showsCompactDashboard {
                Rectangle().fill(Palette.ink.opacity(0.45)).frame(width: 0.6, height: 14)
            }
            systemMetric(.memory, progress: memoryUsage)
        }
    }

    private func systemMetric(_ sort: ProcessSort, progress: Double) -> some View {
        let value = MetricFormatter.percent(progress)
        return Button {
            model.openSystemDetails(sort: sort)
        } label: {
            if showsCompactDashboard {
                SegmentedMetric(title: sort.rawValue, value: value, progress: progress)
            } else {
                CompactMetric(title: sort.rawValue, value: value, progress: progress, color: Palette.strong)
            }
        }
        .buttonStyle(.plain)
        .help(sort == .cpu ? "Procesy używające CPU" : "Procesy używające pamięci")
        .accessibilityLabel("\(sort.rawValue) \(value)")
    }

    private var dashboardHotspot: some View {
        CompactHotspotRow(
            history: model.trafficHistory,
            connectionCost: model.connectionCost,
            expanded: false,
            onToggle: model.toggleHotspotDetails,
            onReset: model.resetHotspotHistory
        )
        .padding(.horizontal, 14)
        .frame(height: 31)
    }

    private var analysisShortcut: some View {
        let showProcesses = model.trafficDetailsShown
        return Button {
            withAnimation(PanelMotion.navigation) {
                if showProcesses { model.toggleSystemDetails() } else { model.toggleTrafficDetails() }
            }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 1) {
                    if showProcesses {
                        Text("CPU \(MetricFormatter.percent(model.system.cpuUsage))")
                        Text("RAM \(MetricFormatter.percent(memoryUsage))")
                    } else {
                        Text("↓ \(RateFormatter.detailed(model.network.instantDownload, unit: model.rateUnit))")
                            .foregroundStyle(Palette.inbound)
                        Text("↑ \(RateFormatter.detailed(model.network.instantUpload, unit: model.rateUnit))")
                            .foregroundStyle(Palette.outbound)
                    }
                }
                .font(.brand(size: 9.5, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .foregroundStyle(Palette.muted)
                InlineNavigationLabel(title: showProcesses ? "PROCESY" : "WYKRES")
                    .foregroundStyle(Palette.strong)
            }
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(showProcesses ? "Otwórz procesy CPU i RAM" : "Otwórz wykres transferu")
        .accessibilityLabel(showProcesses ? "Otwórz procesy CPU i RAM" : "Otwórz wykres transferu")
    }

    private var compactControlsContent: some View {
        HStack(spacing: 0) {
            CompactToggleCard(
                title: model.vpn.title,
                subtitle: model.vpn.subtitle,
                symbol: "shield.lefthalf.filled",
                isOn: model.vpn.mode.isActive,
                disabled: model.isWorking || !model.vpn.mode.isToggleable,
                action: model.toggleVPN
            )

            Rectangle()
                .fill(Palette.line)
                .frame(width: 1, height: 30)

            if model.sleep.configured {
                CompactSleepCard(model: model)
            } else {
                CompactConfigureSleepCard(model: model)
            }
        }
        .frame(height: 48)
    }

}

private struct DetailHeading: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(BrandFonts.heading(22)).foregroundStyle(Palette.ink)
            Text(subtitle).font(.brand(size: 10)).foregroundStyle(Palette.muted).lineLimit(1)
            Spacer(minLength: 4)
            Button(action: onBack) {
                InlineNavigationLabel(title: "WRÓĆ", backwards: true)
            }
            .buttonStyle(InlineActionButtonStyle())
        }
    }
}

private struct WeatherSummary: View {
    @ObservedObject var model: PulseModel
    let expanded: Bool
    @State private var query = ""

    var body: some View {
        if expanded {
            forecast
        } else {
            HStack(spacing: 10) {
                Button(action: model.openWeatherApp) {
                    HStack(spacing: 8) {
                        if model.weather.weatherCode != nil {
                            WeatherGlyph(code: model.weather.weatherCode, size: 20, isDay: model.weather.isDay)
                        } else {
                            Image(systemName: "cloud").font(.system(size: 18))
                        }
                        Text(WeatherDisplay.temperature(model.weather.temperature))
                            .font(.brand(size: 22, weight: .bold)).monospacedDigit()
                            .fixedSize()
                        if let place = model.weather.place {
                            Text(place.name).font(.brand(size: 11)).foregroundStyle(Palette.ink.opacity(0.9))
                                .lineLimit(1).truncationMode(.tail)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Otwórz aplikację Pogoda")
                .frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(Palette.ink.opacity(0.50)).frame(width: 0.6, height: 15)
                Button(action: model.toggleWeatherDetails) {
                    HStack(spacing: 5) {
                        Text(summaryDescription)
                            .font(.brand(size: 11, weight: .medium))
                            .lineLimit(2)
                            .minimumScaleFactor(0.9)
                            .multilineTextAlignment(.trailing)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Palette.strong)
                    }
                    .frame(width: 132, height: 36, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.weather.mode == .ready ? "Pokaż prognozę" : model.weather.outlook)
                .accessibilityHint("Otwiera szczegóły prognozy")
            }
            .foregroundStyle(Palette.ink)
            .padding(.leading, 20)
            .padding(.trailing, 17)
        }
    }

    private var forecast: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                let today = Date.now
                let polish = Date.FormatStyle.dateTime.locale(Locale(identifier: "pl_PL"))
                VStack(alignment: .leading, spacing: 1) {
                    Text(today.formatted(polish.weekday(.wide)).capitalized)
                        .font(.brand(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.strong)
                    Text(today.formatted(polish.day().month(.wide)))
                        .font(BrandFonts.heading(29))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(today.formatted(polish.weekday(.wide).day().month(.wide)))

                VStack(alignment: .leading, spacing: 3) {
                    Button(action: model.openWeatherApp) {
                        HStack(spacing: 5) {
                            WeatherGlyph(code: model.weather.weatherCode, size: 19, isDay: model.weather.isDay)
                            Text(WeatherDisplay.temperature(model.weather.temperature))
                                .font(.brand(size: 22, weight: .bold)).monospacedDigit()
                            if let place = model.weather.place {
                                Text(place.name).font(.brand(size: 10)).foregroundStyle(Palette.muted)
                                    .lineLimit(1).truncationMode(.tail)
                            }
                        }
                    }
                    .foregroundStyle(Palette.ink)
                    .buttonStyle(.plain)
                    .help("Otwórz aplikację Pogoda")
                    Text(model.weather.mode == .ready ? summaryDescription : model.weather.outlook)
                        .font(.brand(size: 11, weight: .medium))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)
                    Button {
                        withAnimation(PanelMotion.navigation) { model.toggleWeatherDetails() }
                    } label: {
                        InlineNavigationLabel(title: "WRÓĆ", backwards: true)
                    }
                    .buttonStyle(InlineActionButtonStyle())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Rectangle()
                .fill(Palette.line)
                .frame(height: 1)
                .padding(.top, 2)
            WeatherDetails(model: model, query: $query)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(alignment: .topLeading) {
            LinearGradient(colors: [Palette.strong.opacity(0.10), .clear],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .allowsHitTesting(false)
        }
    }

    private var summaryDescription: String {
        switch model.weather.mode {
        case .loading: return "Pobieram prognozę"
        case .needsLocation: return "Wybierz miejsce"
        case .notFound: return "Nie znaleziono miejsca"
        case .failure: return "Brak prognozy"
        case .ready: break
        }
        if model.weather.isStale() { return "Prognoza nieaktualna" }
        return WeatherService.rainNotice(for: model.weather.hours)?.compactText
            ?? WeatherDisplay.description(for: model.weather.weatherCode)
    }
}

private struct WeatherDetails: View {
    @ObservedObject var model: PulseModel
    @Binding var query: String
    @AppStorage("weather-v1.range") private var storedRange = ForecastRange.fourHours.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if !displayedHours.isEmpty {
                HStack(alignment: .top, spacing: 7) {
                    Text(outlookText)
                        .font(.brand(size: 10))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Picker("Zakres prognozy", selection: rangeSelection) {
                        ForEach(ForecastRange.allCases) { item in
                            Text(item.rawValue)
                                .tag(item)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 66)
                    .help("Zakres prognozy godzinowej")
                    .snapshotFallback { Label(range.rawValue, systemImage: "chevron.down").font(.brand(size: 10)).foregroundStyle(Palette.muted) }
                }

                HStack(spacing: 5) {
                    ForEach(displayedHours) { hour in
                        WeatherHourTile(hour: hour)
                    }
                }
                .frame(height: 78)
            }

            if model.weather.mode == .ready || model.airQuality != nil {
                WeatherConditionsSection(
                    weather: model.weather,
                    hours: visibleHours,
                    range: range,
                    airQuality: model.airQuality,
                    airQualityLoading: model.airQualityLoading
                )
            }

            HStack(spacing: 6) {
                ZStack(alignment: .leading) {
                    if query.isEmpty {
                        Text("Inna miejscowość")
                            .font(.brand(size: 10.5))
                            .foregroundStyle(Palette.muted)
                            .padding(.leading, 8)
                    }
                    TextField("", text: $query)
                        .accessibilityLabel("Inna miejscowość")
                        .textFieldStyle(.plain)
                        .font(.brand(size: 10.5))
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 8)
                        .onSubmit { model.searchWeather(query) }
                        .snapshotFallback { Color.clear.frame(height: 25) }
                }
                .frame(height: 25)
                .pulseGlass(radius: 9, interactive: true)
                Button("Pokaż") {
                    model.searchWeather(query)
                }
                .buttonStyle(PanelButtonStyle())
                Button {
                    query = ""
                    model.useDeviceLocation()
                } label: {
                    Image(systemName: "location.fill")
                        .font(.brand(size: 10, weight: .bold))
                        .frame(width: 19, height: 19)
                }
                .buttonStyle(PanelButtonStyle())
                .help("Moja lokalizacja")
            }

            HStack(spacing: 8) {
                WeatherSourceMenu(model: model)
                Spacer(minLength: 0)
                Text("AQI: Open-Meteo")
                    .font(.brand(size: 8.5).weight(.medium))
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    private var visibleHours: [ForecastHour] {
        Array(model.weather.hours.prefix(range.hourCount))
    }

    private var displayedHours: [ForecastHour] {
        let stride = range.sampleStride
        return visibleHours.enumerated()
            .filter { $0.offset % stride == 0 }
            .prefix(4)
            .map(\.element)
    }

    private var range: ForecastRange {
        ForecastRange(rawValue: storedRange) ?? .fourHours
    }

    private var rangeSelection: Binding<ForecastRange> {
        Binding(
            get: { range },
            set: { if !RuntimeMode.isPreview { storedRange = $0.rawValue } }
        )
    }

    private var outlookText: String {
        if model.weather.isStale() { return "Nie udało się odświeżyć. To ostatnia prognoza." }
        let outlook = rangeSummaryText
        guard let fallbackFrom = model.weather.fallbackFrom else {
            return outlook
        }
        return "\(fallbackFrom.shortLabel) chwilowo niedostępne. \(outlook)"
    }

    private var rangeSummaryText: String {
        guard !visibleHours.isEmpty else { return model.weather.outlook }
        let low = visibleHours.map(\.temperature).min() ?? 0
        let high = visibleHours.map(\.temperature).max() ?? 0
        return "\(range.rawValue) · \(Int(low.rounded()))-\(Int(high.rounded()))°C"
    }
}

private struct WeatherSourceMenu: View {
    @ObservedObject var model: PulseModel

    var body: some View {
        Menu {
            ForEach([WeatherSource.openMeteo, .icon, .metNo], id: \.rawValue) { source in
                Button {
                    model.selectWeatherSource(source)
                } label: {
                    if source == model.weatherSource {
                        Label(source.label, systemImage: "checkmark")
                    } else {
                        Text(source.label)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("ŹRÓDŁO")
                    .font(.brand(size: 8.5).weight(.bold))
                    .tracking(0.45)
                    .foregroundStyle(Palette.muted)
                Text(model.weather.source.shortLabel)
                    .font(.brand(size: 9).weight(.bold))
                    .foregroundStyle(Palette.strong)
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Model prognozy pogody")
        .snapshotFallback { Text("ŹRÓDŁO  \(model.weather.source.shortLabel)").font(.brand(size: 9.5)).foregroundStyle(Palette.muted) }
    }
}

private struct WeatherConditionsSection: View {
    let weather: WeatherState
    let hours: [ForecastHour]
    let range: ForecastRange
    let airQuality: AirQualitySnapshot?
    var airQualityLoading: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("WARUNKI")
                .font(.brand(size: 8.5).weight(.bold))
                .tracking(0.55)
                .foregroundStyle(Palette.muted)

            if shouldShowApparentTemperature {
                WeatherConditionRow(
                    title: "Odczuwalna",
                    value: WeatherDisplay.temperature(weather.apparentTemperature),
                    detail: "teraz",
                    color: Palette.ink
                )
            }

            WeatherConditionRow(
                title: "Wiatr",
                value: WeatherDisplay.wind(weather.windSpeed),
                detail: windDetail,
                color: windColor
            )
            WeatherConditionRow(
                title: "Opad",
                value: rainValue,
                detail: rainDetail,
                color: rainColor
            )
            WeatherConditionRow(
                title: "Powietrze",
                value: airQuality?.qualityLabel ?? (airQualityLoading ? "pobieram" : "--"),
                detail: airQuality?.detailText ?? (airQualityLoading ? "Open-Meteo AQI" : "Brak odczytu AQI"),
                color: airQualityColor
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private var shouldShowApparentTemperature: Bool {
        guard let apparent = weather.apparentTemperature,
              let temperature = weather.temperature else {
            return false
        }
        return abs(apparent - temperature) >= 2
    }

    private var windDetail: String {
        guard let gusts = weather.windGusts else { return "porywy --" }
        return "porywy \(WeatherDisplay.wind(gusts))"
    }

    fileprivate var rainValue: String {
        guard hours.contains(where: { $0.precipitation != nil || $0.precipitationProbability != nil }) else { return "--" }
        let total = hours.compactMap(\.precipitation).reduce(0, +)
        if total >= 0.1 {
            return WeatherDisplay.rainfall(total)
        }
        guard let probability = maxRainProbability else { return "0 mm" }
        return "\(probability)%"
    }

    private var rainDetail: String {
        var parts: [String] = []
        if let probability = maxRainProbability {
            parts.append("max \(probability)%")
        }
        parts.append(range.rawValue)
        return parts.joined(separator: " · ")
    }

    private var maxRainProbability: Int? {
        hours.compactMap(\.precipitationProbability).max()
    }

    private var windColor: Color {
        if (weather.windGusts ?? 0) >= 40 || (weather.windSpeed ?? 0) >= 30 {
            return Palette.warning
        }
        return Palette.ink
    }

    private var rainColor: Color {
        let total = hours.compactMap(\.precipitation).reduce(0, +)
        if total >= 2 || (maxRainProbability ?? 0) >= 60 {
            return Palette.inbound
        }
        return Palette.ink
    }

    private var airQualityColor: Color {
        guard let aqi = airQuality?.europeanAQI else { return Palette.muted }
        if aqi >= 81 { return Palette.danger }
        if aqi >= 61 { return Palette.warning }
        return Palette.ink
    }
}

private struct WeatherConditionRow: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.brand(size: 9).weight(.semibold))
                .foregroundStyle(Palette.muted)
                .frame(width: 58, alignment: .leading)
            Text(value)
                .font(.brand(size: 10).weight(.bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .frame(width: 64, alignment: .leading)
            Text(detail)
                .font(.brand(size: 8.5).weight(.medium))
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Spacer(minLength: 0)
        }
        .frame(height: 17)
    }
}

private struct WeatherHourTile: View {
    let hour: ForecastHour

    var body: some View {
        VStack(spacing: 3) {
            Text(hour.shortTime)
                .font(.brand(size: 9.5).weight(.bold))
                .foregroundStyle(Palette.muted)
                .monospacedDigit()
            WeatherGlyph(code: hour.weatherCode, size: 18, isDay: hour.isDay)
            Text(WeatherDisplay.temperature(hour.temperature))
                .font(.brand(size: 16, weight: .bold))
                .foregroundStyle(Palette.ink)
                .monospacedDigit()
            Text(WeatherDisplay.precipitationLabel(for: hour))
                .font(.brand(size: 9).weight(.bold))
                .foregroundStyle(Palette.muted)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .frame(height: 78)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct CompactRateReadout: View {
    let label: String
    let symbol: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(label, systemImage: symbol)
                .font(.brand(size: 9.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(color)
            MeasurementValue(value: value, color: color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 44)
    }
}

private struct DashboardRate: View {
    let value: String
    let symbol: String
    let color: Color

    var body: some View {
        let split = value.lastIndex(of: " ") ?? value.endIndex
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(color)
                .fixedSize()
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(String(value[..<split]))
                    .font(.brand(size: 36, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
                    .minimumScaleFactor(0.38)
                Text(String(value[split...].dropFirst()))
                    .font(.brand(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .fixedSize()
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
}

private struct MeasurementValue: View {
    let value: String
    let color: Color
    var size: CGFloat = 24

    var body: some View {
        let parts = value.split(separator: " ", maxSplits: 1)
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(String(parts.first ?? "--"))
                .font(.brand(size: size, weight: .bold))
                .foregroundStyle(Palette.ink)
            if parts.count > 1 {
                Text(String(parts[1]))
                    .font(.brand(size: 10, weight: .semibold))
                    .foregroundStyle(color)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .accessibilityLabel(value)
    }
}

private struct SegmentedMetric: View {
    let title: String
    let value: String
    let progress: Double

    var body: some View {
        let count = 20
        let color = Palette.metric
        HStack(spacing: 8) {
            Text(title)
                .font(.brand(size: 10, weight: .semibold))
                .foregroundStyle(Palette.ink.opacity(0.9))
            HStack(spacing: 1.3) {
                ForEach(0..<count, id: \.self) { index in
                    Rectangle()
                        .fill(Palette.ink.opacity(0.16))
                        .overlay(alignment: .leading) {
                            GeometryReader { segment in
                                let fraction = min(1, max(0, progress * Double(count) - Double(index)))
                                Rectangle().fill(color)
                                    .frame(width: segment.size.width * fraction)
                            }
                        }
                }
            }
            .frame(height: 6)
            Text(value)
                .font(.brand(size: 13.5, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .frame(minWidth: 29, alignment: .trailing)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .contentShape(Rectangle())
    }
}

private struct WiFiNetworkPicker: View {
    @ObservedObject var model: PulseModel
    @State private var password = ""
    @State private var hotspotName = ""
    @State private var editsHotspot = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Rectangle()
                .fill(Palette.line)
                .frame(height: 1)

            if let network = model.wifiPasswordRequest {
                Text("Hasło do \(network.name)")
                    .font(.brand(size: 10).weight(.bold))
                    .foregroundStyle(Palette.ink)
                HStack(spacing: 6) {
                    SecureField("Hasło Wi-Fi", text: $password)
                        .textFieldStyle(.plain)
                        .font(.brand(size: 10.5))
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .pulseGlass(radius: 9, interactive: true)
                        .onSubmit { connect(network) }
                    Button("Połącz") {
                        connect(network)
                    }
                    .buttonStyle(PanelButtonStyle())
                    .disabled(password.isEmpty)
                }
            } else {
                personalHotspotSection

                Rectangle()
                    .fill(Palette.line)
                    .frame(height: 1)

                HStack {
                    Text("DOSTĘPNE SIECI")
                        .font(.brand(size: 8.5).weight(.bold))
                        .tracking(0.55)
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    Button {
                        model.scanWiFiNetworks()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.brand(size: 9, weight: .bold))
                    }
                    .buttonStyle(PanelButtonStyle())
                    .disabled(model.wifiScanInProgress || model.wifiAwaitingLocationAccess)
                }

                if model.wifiAwaitingLocationAccess {
                    Text("Potwierdź dostęp w oknie macOS, aby zobaczyć nazwy sieci.")
                        .font(.brand(size: 9.5))
                        .foregroundStyle(Palette.muted)
                        .frame(height: 28)
                } else if model.wifiNeedsLocationAccess {
                    Button {
                        model.openWiFiLocationSettings()
                    } label: {
                        HStack(spacing: 6) {
                            Text("Włącz Szlauch w Usługach lokalizacji")
                            Spacer(minLength: 4)
                            Image(systemName: "arrow.up.forward.app")
                        }
                        .font(.brand(size: 9.5, weight: .medium))
                        .foregroundStyle(Palette.strong)
                        .padding(.horizontal, 8)
                        .frame(height: 30)
                        .pulseGlass(radius: 9, interactive: true)
                    }
                    .buttonStyle(.plain)
                    .help("Otwórz Ustawienia systemowe")
                } else if model.wifiScanInProgress && model.wifiNetworks.isEmpty {
                    Text("Szukam pobliskich sieci...")
                        .font(.brand(size: 10))
                        .foregroundStyle(Palette.muted)
                        .frame(height: 28)
                } else if model.wifiNetworks.isEmpty {
                    Text("Nie znaleziono pobliskich sieci.")
                        .font(.brand(size: 10))
                        .foregroundStyle(Palette.muted)
                        .frame(height: 28)
                } else {
                    ScrollView(.vertical, showsIndicators: model.wifiNetworks.count > 4) {
                        LazyVStack(spacing: 4) {
                            ForEach(model.wifiNetworks) { network in
                                WiFiNetworkRow(
                                    network: network,
                                    selected: WiFiIdentity.matches(model.wifi.networkName, network.name),
                                    connecting: model.wifiConnectingName == network.name
                                ) {
                                    model.connectWiFi(network)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 215)
                }
            }

            if let error = model.wifiConnectionError {
                if let option = model.wifiPasswordCandidate {
                    Button("Użyj hasła") { model.requestWiFiPassword(option) }
                        .buttonStyle(InlineActionButtonStyle())
                }
                Text(error)
                    .font(.brand(size: 9.5))
                    .foregroundStyle(Palette.danger)
                    .lineLimit(2)
            }
        }
    }

    private var personalHotspotSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("HOTSPOT OSOBISTY")
                    .font(.brand(size: 9.5).weight(.bold))
                    .tracking(0.55)
                    .foregroundStyle(Palette.muted)
                Spacer()
                Button(editsHotspot ? "ANULUJ" : model.personalHotspotName == nil ? "USTAW" : "ZMIEŃ") {
                    hotspotName = model.hotspotNameForEditing
                    editsHotspot.toggle()
                }
                .buttonStyle(InlineActionButtonStyle())
            }

            if editsHotspot {
                HStack(spacing: 6) {
                    TextField("Nazwa hotspotu telefonu", text: $hotspotName)
                        .textFieldStyle(.plain)
                        .font(.brand(size: 10.5))
                        .padding(.horizontal, 8)
                        .frame(height: 27)
                        .pulseGlass(radius: 9, interactive: true)
                        .onSubmit(saveHotspot)
                    Button("Zapisz") {
                        saveHotspot()
                    }
                    .buttonStyle(PanelButtonStyle())
                    .disabled(PersonalHotspotStore.normalizedName(hotspotName) == nil)
                }
            } else if let name = model.personalHotspotName {
                PersonalHotspotRow(
                    name: name,
                    selected: WiFiIdentity.matches(model.wifi.networkName, name),
                    connecting: model.wifiConnectingName == name
                ) {
                    model.connectPersonalHotspot()
                }
            } else {
                Text("Ustaw telefon raz, potem przełączaj się jednym kliknięciem.")
                    .font(.brand(size: 9.5))
                    .foregroundStyle(Palette.muted)
                    .frame(height: 27)
            }
        }
    }

    private func connect(_ network: WiFiNetworkOption) {
        guard !password.isEmpty else { return }
        model.connectWiFi(network, password: password)
        password = ""
    }

    private func saveHotspot() {
        guard PersonalHotspotStore.normalizedName(hotspotName) != nil else { return }
        model.setPersonalHotspotName(hotspotName)
        hotspotName = model.personalHotspotName ?? ""
        editsHotspot = false
    }
}

private struct PersonalHotspotRow: View {
    let name: String
    let selected: Bool
    let connecting: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "personalhotspot")
                    .font(.brand(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.strong)
                    .frame(width: 15)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(.brand(size: 10.5).weight(.bold))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                    Text(selected ? "Połączono" : "Połącz z telefonem")
                        .font(.brand(size: 8.5, weight: .medium))
                        .foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 4)
                if connecting {
                    Text("Łączę")
                        .foregroundStyle(Palette.muted)
                } else if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Palette.strong)
                } else {
                    Text("POŁĄCZ")
                        .foregroundStyle(Palette.strong)
                }
            }
            .font(.brand(size: 9).weight(.semibold))
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(
                selected ? Palette.soft : Palette.surface,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(connecting || selected)
    }
}

private struct WiFiNetworkRow: View {
    let network: WiFiNetworkOption
    let selected: Bool
    let connecting: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: network.signalSymbol)
                    .font(.brand(size: 10, weight: .semibold))
                    .foregroundStyle(network.signal <= -78 ? Palette.warning : Palette.strong)
                    .frame(width: 15)
                Text(network.name)
                    .font(.brand(size: 10.5).weight(selected ? .bold : .medium))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if network.secured {
                    Image(systemName: "lock.fill")
                        .font(.brand(size: 8, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                }
                if connecting {
                    Text("Łączę")
                        .foregroundStyle(Palette.muted)
                } else if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Palette.strong)
                }
            }
            .font(.brand(size: 9).weight(.semibold))
            .padding(.horizontal, 8)
            .frame(height: 27)
            .background(
                selected ? Palette.soft : Palette.surface,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(connecting || selected)
    }
}

private struct TrafficDetails: View {
    @ObservedObject var model: PulseModel
    @State private var range = TrafficRange.quarterHour

    var body: some View {
        let window = TrafficWindow.make(
            from: model.trafficHistory,
            rateHistory: model.trafficRateHistory,
            range: range
        )
        let prefix = window.hasPartialMinute ? "≈ " : ""
        VStack(alignment: .leading, spacing: 7) {
            Rectangle()
                .fill(Palette.line)
                .frame(height: 1)

            HStack(spacing: 5) {
                ForEach(TrafficRange.allCases) { item in
                    Button(item.rawValue) {
                        withAnimation(PanelMotion.selection) {
                            range = item
                        }
                    }
                    .buttonStyle(WeatherSourceButtonStyle(active: range == item))
                }
                Spacer(minLength: 0)
                RateUnitPicker(unit: model.rateUnit, onSelect: model.setRateUnit)

            }

            TransferChart(
                samples: window.chartSamples,
                start: window.start,
                end: window.end,
                unit: model.rateUnit
            )
                .frame(height: 132)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 6) {
                TrafficMetric(
                    title: "POBRANO",
                    value: prefix + MetricFormatter.mobileData(window.totals.download),
                    color: Palette.inbound
                )
                TrafficMetric(
                    title: "WYSŁANO",
                    value: prefix + MetricFormatter.mobileData(window.totals.upload),
                    color: Palette.outbound
                )
                TrafficMetric(
                    title: range == .today ? "MAX 15′ ↓" : "MAX ↓",
                    value: RateFormatter.detailed(window.maximumDownload, unit: model.rateUnit),
                    color: Palette.inbound
                )
                TrafficMetric(
                    title: range == .today ? "MAX 15′ ↑" : "MAX ↑",
                    value: RateFormatter.detailed(window.maximumUpload, unit: model.rateUnit),
                    color: Palette.outbound
                )
            }

            Text(
                "Średnia zakresu: ↓ \(RateFormatter.detailed(window.averageDownload, unit: model.rateUnit))"
                    + "  ↑ \(RateFormatter.detailed(window.averageUpload, unit: model.rateUnit))"
            )
            .font(.brand(size: 9.5))
            .foregroundStyle(Palette.muted)
            .monospacedDigit()
            .help("≈ oznacza szacunek dla niepełnej minuty na początku zakresu. Dziś: maksima ze średnich kwadransowych, w tym z bieżącego kwadransa.")

            TodayTrafficSummary(
                history: model.trafficHistory,
                activeRoute: model.activeTrafficRoute
            )
        }
    }
}

private struct RateUnitPicker: View {
    let unit: RateDisplayUnit
    let onSelect: (RateDisplayUnit) -> Void

    var body: some View {
        Menu {
            ForEach(RateDisplayUnit.allCases) { item in
                Button {
                    withAnimation(PanelMotion.selection) { onSelect(item) }
                } label: {
                    if item == unit {
                        Label("\(item.rawValue) · \(item.description)", systemImage: "checkmark")
                    } else {
                        Text("\(item.rawValue) · \(item.description)")
                    }
                }
            }
        } label: {
            Text(unit.rawValue)
                .font(.brand(size: 8.5, weight: .semibold, design: .monospaced))
                .frame(minWidth: 36)
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .frame(width: 62)
        .tint(Palette.muted)
        .accessibilityLabel("Jednostka transferu")
        .help("MB/s: megabajty. Mb/s: megabity używane w prędkościach łącza.")
        .snapshotFallback { Label(unit.rawValue, systemImage: "chevron.down").font(.brand(size: 10)).foregroundStyle(Palette.muted) }
    }
}

private struct SystemDetails: View {
    @ObservedObject var model: PulseModel

    private var values: [ProcessUsage] {
        model.processSort == .cpu ? model.system.cpuProcesses : model.system.memoryProcesses
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("RDZENIE").tracking(0.7)
                Spacer()
                Text("\(model.system.coreUsages.count) rdzeni")
            }
            .font(.brand(size: 9.5))
            .foregroundStyle(Palette.muted)
            CoreUsageSkyline(usages: model.system.coreUsages)

            HStack(spacing: 18) {
                ForEach(ProcessSort.allCases, id: \.rawValue) { sort in
                    Button {
                        model.processSort = sort
                    } label: {
                        Text(sort == .cpu ? "Procesor" : "Pamięć")
                            .font(.brand(size: 12, weight: model.processSort == sort ? .bold : .regular))
                            .foregroundStyle(model.processSort == sort ? Palette.ink : Palette.muted)
                            .padding(.vertical, 5)
                            .overlay(alignment: .bottom) {
                                if model.processSort == sort {
                                    Rectangle().fill(Palette.strong).frame(height: 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.processSort == sort ? [.isSelected] : [])
                }
                Spacer()
                Text("TOP \(values.count)")
                    .font(.brand(size: 9.5))
                    .foregroundStyle(Palette.muted)
            }

            if values.isEmpty {
                Text("Odczytuję procesy...")
                    .font(.brand(size: 12))
                    .foregroundStyle(Palette.muted)
                    .frame(height: 100, alignment: .topLeading)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(values.enumerated()), id: \.element.id) { index, process in
                        HStack(spacing: 9) {
                            Text(String(index + 1))
                                .font(.brand(size: 9.5))
                                .foregroundStyle(Palette.muted)
                                .frame(width: 12, alignment: .leading)
                            Text(process.name)
                                .font(.brand(size: 12, weight: .semibold))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(model.processSort == .cpu
                                 ? "\(Int(process.cpu.rounded()))%"
                                 : MetricFormatter.applicationMemory(process.memoryBytes))
                                .font(.brand(size: 12, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(index == 0 ? Palette.strong : Palette.ink)
                        }
                        .foregroundStyle(Palette.ink)
                        .frame(height: 22)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(Palette.line.opacity(0.45)).frame(height: 0.5)
                        }
                    }
                }
            }
            Text(model.processSort == .cpu
                 ? "Co 5 s · 100% CPU oznacza jeden rdzeń."
                 : "Co 5 s · pamięć rezydentna procesów (RSS).")
                .font(.brand(size: 9.5))
                .foregroundStyle(Palette.muted)
        }
    }
}

private struct CoreUsageSkyline: View {
    let usages: [Double]

    var body: some View {
        if usages.isEmpty {
            Text("Odczytuję rdzenie...")
                .font(.brand(size: 9))
                .foregroundStyle(Palette.muted)
                .frame(height: 34, alignment: .leading)
        } else {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(usages.enumerated()), id: \.offset) { index, usage in
                    CoreUsageMeter(index: index, usage: usage)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 34)
        }
    }
}

private struct CoreUsageMeter: View {
    let index: Int
    let usage: Double

    var body: some View {
        VStack(spacing: 3) {
            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(Palette.muted.opacity(0.18))
                Capsule()
                    .fill(Palette.metric.opacity(0.86))
                    .frame(height: max(2, 24 * min(max(usage, 0), 1)))
            }
            .frame(width: 5, height: 24)
            Text("\(index + 1)")
                .font(.brand(size: 8).weight(.semibold))
                .foregroundStyle(Palette.muted)
        }
        .frame(height: 34)
    }
}



private struct TransferChart: View {
    let samples: [TrafficChartSample]
    let start: Date
    let end: Date
    let unit: RateDisplayUnit
    var live = false

    private var horizontalLevels: [Double] { live ? [1, 0.5, 0] : [1, 0.75, 0.5, 0.25, 0] }
    private var verticalLevels: [Double] { live ? [0, 1] : [0, 1.0 / 3.0, 2.0 / 3.0, 1] }

    private func tick(_ value: Double) -> String {
        var label = RateFormatter.axisValue(value, unit: unit)
        if live && label.contains(",") {
            while label.last == "0" { label.removeLast() }
            if label.last == "," { label.removeLast() }
        }
        return label
    }

    var body: some View {
        let maximum = yMaximum
        let chars = max(tick(maximum).count, tick(maximum / 2).count)
        let axisWidth: CGFloat = live ? CGFloat(chars) * 6.4 + 8 : 58
        let top: CGFloat = live ? 10 : 16
        let bottom: CGFloat = live ? 21 : 18
        GeometryReader { geometry in
            let plot = CGRect(x: axisWidth, y: top,
                              width: max(1, geometry.size.width - axisWidth - 5),
                              height: max(1, geometry.size.height - top - bottom))
            ZStack(alignment: .topLeading) {
                axes(plot: plot, maximum: maximum)
                if samples.isEmpty {
                    if !live {
                        Text("Zbieram próbki co 5 s")
                            .font(.brand(size: 9.5, weight: .medium))
                            .foregroundStyle(Palette.muted)
                            .position(x: plot.midX, y: plot.midY)
                    }
                } else {
                    trace(\.download, color: Palette.inbound, maximum: maximum, plot: plot)
                    trace(\.upload, color: Palette.outbound, maximum: maximum, plot: plot)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(live ? "Transfer z ostatnich 30 sekund" : "Transfer w czasie, skala liniowa")
    }

    @ViewBuilder
    private func axes(plot: CGRect, maximum: Double) -> some View {
        let labelWidth = plot.minX - 6
        let font = live ? Font.brand(size: 10) : Font.brand(size: 9, weight: .medium, design: .monospaced)
        if !live {
            Text(unit.rawValue)
                .font(.brand(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(Palette.muted)
                .position(x: labelWidth - 13, y: 6)
        }
        ForEach(horizontalLevels, id: \.self) { level in
            let y = plot.minY + CGFloat(1 - level) * plot.height
            Text(tick(maximum * level))
                .font(font).monospacedDigit()
                .foregroundStyle(live ? Palette.ink : Palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: labelWidth, alignment: .trailing)
                .position(x: labelWidth / 2, y: y)
            Path { path in
                path.move(to: CGPoint(x: plot.minX, y: y))
                path.addLine(to: CGPoint(x: plot.maxX, y: y))
            }
            .stroke(live ? Palette.inbound.opacity(0.58) : Palette.line,
                    style: StrokeStyle(lineWidth: 0.65, dash: level == 0 ? [] : [1, 3]))
        }
        if live {
            Path { path in
                path.move(to: CGPoint(x: plot.minX, y: plot.minY))
                path.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
                path.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                for level in horizontalLevels {
                    let y = plot.maxY - CGFloat(level) * plot.height
                    path.move(to: CGPoint(x: plot.minX - 3, y: y))
                    path.addLine(to: CGPoint(x: plot.minX, y: y))
                }
            }
            .stroke(Palette.ink.opacity(0.82), lineWidth: 0.65)
        }
        ForEach(verticalLevels, id: \.self) { level in
            let x = plot.minX + CGFloat(level) * plot.width
            if !live {
                Path { path in
                    path.move(to: CGPoint(x: x, y: plot.minY))
                    path.addLine(to: CGPoint(x: x, y: plot.maxY))
                }
                .stroke(Palette.line.opacity(0.26), style: StrokeStyle(lineWidth: 0.5, dash: [2, 4]))
            }
            Text(live ? (level == 0 ? "−30 s" : "teraz") : timeLabel(at: level))
                .font(font).monospacedDigit()
                .foregroundStyle(live ? Palette.ink : Palette.muted)
                .frame(width: 37)
                .position(x: timeLabelPosition(for: level, in: plot), y: plot.maxY + (live ? 13 : 10))
        }
    }

    @ViewBuilder
    private func trace(_ key: KeyPath<TrafficChartSample, Double>, color: Color, maximum: Double, plot: CGRect) -> some View {
        let path = paths(for: key, maximum: maximum, in: plot)
        path.area.fill(LinearGradient(
            colors: [color.opacity(live ? 0.24 : 0.13), color.opacity(0.01)],
            startPoint: .top, endPoint: .bottom
        ))
        path.line.stroke(color, style: chartStroke)
            .shadow(color: color.opacity(live ? 0.42 : 0), radius: live ? 2 : 0)
        if live, let last = samples.last {
            let y = plot.maxY - CGFloat(last[keyPath: key] / maximum) * plot.height
            Circle().fill(color)
                .overlay(Circle().strokeBorder(Palette.ink, lineWidth: 0.85))
                .frame(width: 5, height: 5)
                .position(x: plot.maxX, y: y)
        }
    }

    private var yMaximum: Double {
        let peak = max(
            samples.map(\.download).max() ?? 0,
            samples.map(\.upload).max() ?? 0,
            1024
        )
        let unit = peak >= 1_000_000 ? 1_000_000.0 : 1_000.0
        let scaled = peak / unit
        let magnitude = pow(10, floor(log10(max(scaled, 1))))
        let normalized = scaled / magnitude
        let nice = normalized <= 1 ? 1.0 : normalized <= 2 ? 2.0 : normalized <= 5 ? 5.0 : 10.0
        return nice * magnitude * unit
    }

    private var chartStroke: StrokeStyle {
        StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)
    }

    private func paths(
        for keyPath: KeyPath<TrafficChartSample, Double>,
        maximum: Double,
        in plot: CGRect
    ) -> (line: Path, area: Path) {
        let duration = max(end.timeIntervalSince(start), 1)
        func x(_ date: Date) -> CGFloat {
            let elapsed = min(max(date.timeIntervalSince(start), 0), duration)
            return plot.minX + CGFloat(elapsed / duration) * plot.width
        }

        var line = Path()
        var area = Path()
        var previousEnd: Date?
        for sample in samples {
            let from = x(sample.timestamp)
            let to = x(sample.intervalEnd ?? sample.timestamp)
            let normalized = min(max(sample[keyPath: keyPath] / maximum, 0), 1)
            let y = plot.maxY - CGFloat(normalized) * plot.height
            let point = CGPoint(x: from, y: y)
            // Do not interpolate a network trace over sleep or missing measurements.
            let gap = live ? TrafficChartSample.liveGap : 2 * TrafficRateSample.interval
            if let previousEnd, sample.timestamp.timeIntervalSince(previousEnd) <= gap {
                line.addLine(to: point)
            } else {
                if let previousEnd {
                    area.addLine(to: CGPoint(x: x(previousEnd), y: plot.maxY))
                    area.closeSubpath()
                }
                line.move(to: point)
                line.addLine(to: point)
                area.move(to: CGPoint(x: from, y: plot.maxY))
            }
            area.addLine(to: point)
            if let intervalEnd = sample.intervalEnd {
                // A daily value describes the entire elapsed interval, not just its start.
                line.addLine(to: CGPoint(x: to, y: y))
                area.addLine(to: CGPoint(x: to, y: y))
                previousEnd = intervalEnd
            } else {
                previousEnd = sample.timestamp
            }
        }
        if let previousEnd {
            area.addLine(to: CGPoint(x: x(previousEnd), y: plot.maxY))
            area.closeSubpath()
        }
        return (line, area)
    }

    private func timeLabel(at fraction: Double) -> String {
        let duration = max(end.timeIntervalSince(start), 1)
        return Self.timeFormatter.string(
            from: start.addingTimeInterval(duration * fraction)
        )
    }

    private func timeLabelPosition(for fraction: Double, in plot: CGRect) -> CGFloat {
        if live { return fraction == 0 ? plot.minX + 5 : plot.maxX - 10 }
        if fraction == 0 {
            return plot.minX + 15
        }
        if fraction == 1 {
            return plot.maxX - 15
        }
        return plot.minX + CGFloat(fraction) * plot.width
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}

private struct TrafficMetric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Circle()
                    .fill(color)
                    .frame(width: 5, height: 5)
                Text(title)
            }
            .font(.brand(size: 9.5).weight(.bold))
            .tracking(0.3)
            .foregroundStyle(Palette.muted)
            Text(value)
                .font(.brand(size: 9.5).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 32)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

private struct TodayTrafficSummary: View {
    let history: TrafficHistoryState
    let activeRoute: TrafficRoute

    private var all: TrafficTotals { history.todayTotals() }
    private var wifi: TrafficTotals { history.todayTotals(for: .wifi) }
    private var hotspot: TrafficTotals { history.todayTotals(for: .hotspot) }
    private var other: TrafficTotals { history.todayTotals(for: .other) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("DZIŚ · CAŁY RUCH")
                    .font(.brand(size: 9.5).weight(.bold))
                    .tracking(0.5)
                    .foregroundStyle(Palette.muted)
                Spacer()
                Text("↓ \(MetricFormatter.mobileData(all.download))  ↑ \(MetricFormatter.mobileData(all.upload))")
                    .font(.brand(size: 10).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
            }
            routeRow("Wi-Fi", route: .wifi, totals: wifi)
            routeRow("Hotspot", route: .hotspot, totals: hotspot)
            if other.total > 0 {
                routeRow("Inne", route: .other, totals: other)
            }
            if let reset = history.hotspotReset, Calendar.current.isDateInToday(reset.day) {
                Text("Bilans Maca obejmuje także ruch sprzed resetu hotspotu.")
                    .font(.brand(size: 9.5))
                    .foregroundStyle(Palette.muted)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func routeRow(
        _ name: String,
        route: TrafficRoute,
        totals: TrafficTotals
    ) -> some View {
        HStack(spacing: 4) {
            Text(name)
                .foregroundStyle(Palette.muted)
            if activeRoute == route {
                Text("TERAZ")
                    .font(.brand(size: 9.5).weight(.bold))
                    .tracking(0.35)
                    .foregroundStyle(Palette.strong)
                    .padding(.horizontal, 4)
                    .frame(height: 13)
                    .background(Palette.strong.opacity(0.12), in: Capsule())
            }
            Spacer(minLength: 4)
            Text("↓ \(MetricFormatter.mobileData(totals.download))   ↑ \(MetricFormatter.mobileData(totals.upload))")
                .foregroundStyle(Palette.ink)
        }
        .font(.brand(size: 9.5).weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
    }
}

private struct CompactMetric: View {
    let title: String
    let value: String
    let progress: Double
    var color: Color = Palette.metric

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                    .font(.brand(size: 9).weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(Palette.muted)
                Spacer()
                Text(value)
                    .font(.brand(size: 20, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Palette.line.opacity(0.55))
                    Capsule()
                        .fill(color)
                        .frame(width: max(3, geometry.size.width * min(max(progress, 0), 1)))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .frame(height: 42)
    }
}

private struct CompactHotspotRow: View {
    @State private var resetConfirmationShown = false
    let history: TrafficHistoryState
    let connectionCost: ConnectionCost
    let expanded: Bool
    let onToggle: () -> Void
    let onReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !expanded {
                let today = history.hotspotDays(count: 1).first?.totals ?? TrafficTotals()
                HStack(spacing: 7) {
                    Image(systemName: "personalhotspot")
                        .foregroundStyle(connectionCost.isMetered ? Palette.strong : Palette.muted)
                    Text("Hotspot")
                        .font(.brand(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(connectionCost.isMetered ? "aktywny · dziś" : "dziś")
                        .font(.brand(size: 10))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    HStack(spacing: 7) {
                        Text("↓ \(MetricFormatter.mobileData(today.download))").foregroundStyle(Palette.inbound)
                        Text("↑ \(MetricFormatter.mobileData(today.upload))").foregroundStyle(Palette.outbound)
                    }
                    .font(.brand(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    Button(action: onToggle) { InlineNavigationLabel(title: "7 DNI") }
                        .buttonStyle(InlineActionButtonStyle())
                }
            }

            if expanded {
                let days = history.hotspotDays()
                let maximumDownload = max(days.map(\.totals.download).max() ?? 0, 1)
                HStack {
                    Text("DZIEŃ")
                    Spacer()
                    Text("POBRANO")
                        .foregroundStyle(Palette.inbound)
                    Text("WYSŁANO")
                        .frame(width: 62, alignment: .trailing)
                        .foregroundStyle(Palette.outbound)
                }
                .font(.brand(size: 9.5, weight: .semibold))
                .tracking(0.35)
                .foregroundStyle(Palette.muted)

                ForEach(days) { day in
                    HotspotDayRow(usage: day, maximumDownload: maximumDownload)
                }

                HStack {
                    Text("Pomiar lokalny · zapis przez 31 dni")
                        .font(.brand(size: 9.5))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    Button("Wyzeruj") {
                        resetConfirmationShown = true
                    }
                    .buttonStyle(PanelButtonStyle())
                    .help("Wyzeruj dzienną historię hotspotu")
                }
            }
        }
        .padding(.horizontal, 0)
        .padding(.top, expanded ? 8 : 0)
        .padding(.bottom, expanded ? 3 : 0)
        .confirmationDialog("Wyzerować statystyki hotspotu?", isPresented: $resetConfirmationShown) {
            Button("Wyzeruj hotspot", role: .destructive, action: onReset)
            Button("Anuluj", role: .cancel) {}
        } message: {
            Text("Zaczniesz liczyć hotspot od teraz. Historia całego ruchu Maca pozostanie bez zmian.")
        }
        .overlay(alignment: .top) {
            if expanded { Rectangle().fill(Palette.line).frame(height: 1) }
        }
    }
}

private struct HotspotDayRow: View {
    let usage: HotspotDayUsage
    let maximumDownload: UInt64

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.dateFormat = "E d MMM"
        return formatter
    }()

    private var label: String {
        if Calendar.current.isDateInToday(usage.day) { return "DZIŚ" }
        if Calendar.current.isDateInYesterday(usage.day) { return "WCZORAJ" }
        return Self.formatter.string(from: usage.day).uppercased()
    }

    var body: some View {
        HStack(spacing: 7) {
            Text(label)
                .font(.brand(size: 9.5))
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
                .frame(width: 76, alignment: .leading)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Palette.line.opacity(0.45))
                    Capsule()
                        .fill(Palette.inbound.opacity(0.9))
                        .frame(
                            width: usage.totals.download == 0
                                ? 0
                                : max(3, geometry.size.width * Double(usage.totals.download) / Double(maximumDownload))
                        )
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 3)
            Spacer(minLength: 2)
            Text(MetricFormatter.mobileData(usage.totals.download))
                .foregroundStyle(Palette.ink)
                .frame(width: 70, alignment: .trailing)
            Text(MetricFormatter.mobileData(usage.totals.upload))
                .foregroundStyle(Palette.muted)
                .frame(width: 62, alignment: .trailing)
        }
        .font(.brand(size: 11, weight: .semibold))
        .monospacedDigit()
        .frame(height: 31)
    }
}

private struct CompactToggleCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let isOn: Bool
    let disabled: Bool
    let action: () -> Void

    private var label: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.brand(size: 12, weight: .semibold))
                .foregroundStyle(isOn ? Palette.strong : Palette.muted)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.brand(size: 10.5).weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text(subtitle)
                    .font(.brand(size: 9))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .help(subtitle)
            }
            Spacer(minLength: 0)
        }
    }

    var body: some View {
        Toggle(
            isOn: Binding(
                get: { isOn },
                set: { _ in action() }
            )
        ) {
            label
        }
        .toggleStyle(SwitchToggleStyle(tint: Palette.action))
        .controlSize(.small)
        .snapshotFallback {
            HStack(spacing: 2) {
                label
                SnapshotSwitch(isOn: isOn)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1)
    }
}

private struct CompactSleepCard: View {
    @ObservedObject var model: PulseModel

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "moon.fill")
                .font(.brand(size: 12, weight: .semibold))
                .foregroundStyle(model.sleep.mode.isPreventingSleep ? Palette.strong : Palette.muted)
            VStack(alignment: .leading, spacing: 2) {
                Text("Nie usypiaj")
                    .font(.brand(size: 10.5).weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text(model.sleep.mode.label)
                    .font(.brand(size: 9))
                    .foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 1)
            Toggle(
                "",
                isOn: Binding(
                    get: { model.sleep.mode.isPreventingSleep },
                    set: { _ in model.toggleSleep() }
                )
            )
            .labelsHidden()
            .accessibilityLabel("Nie usypiaj")
            .toggleStyle(SwitchToggleStyle(tint: Palette.action))
            .controlSize(.small)
            .snapshotFallback { SnapshotSwitch(isOn: model.sleep.mode.isPreventingSleep) }
        }
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .disabled(model.isWorking)
        .opacity(model.isWorking ? 0.55 : 1)
    }
}

private struct CompactConfigureSleepCard: View {
    @ObservedObject var model: PulseModel

    var body: some View {
        Button {
            model.requestSleepConfiguration()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "moon.fill")
                    .font(.brand(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.strong)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nie usypiaj")
                        .font(.brand(size: 10.5).weight(.bold))
                        .foregroundStyle(Palette.ink)
                    Text("Zgoda raz")
                        .font(.brand(size: 9))
                        .foregroundStyle(Palette.muted)
                }
                Spacer()
            }
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
        }
        .buttonStyle(.plain)
        .disabled(model.isWorking)
    }
}

// Only used by --snapshot: ImageRenderer does not render AppKit-backed switches.
private struct SnapshotSwitch: View {
    let isOn: Bool

    var body: some View {
        let control = Toggle("", isOn: .constant(isOn))
            .labelsHidden()
            .toggleStyle(SwitchToggleStyle(tint: Palette.action))
            .controlSize(.small)
            .tint(Palette.action)
            .environment(\.colorScheme, .dark)
        if let image = renderNativeControls(control, size: NSSize(width: 44, height: 22)) {
            Image(decorative: image, scale: 2)
        } else {
            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(isOn ? Palette.strong : Palette.muted)
                .frame(width: 44, height: 22)
        }
    }
}

private struct SleepPermissionPrompt: View {
    @ObservedObject var model: PulseModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.brand(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.strong)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Jednorazowa zgoda macOS")
                        .font(.brand(size: 11, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    Text("Hasło wpisujesz w oknie systemu. Szlauch go nie widzi ani nie zapisuje; zgoda służy tylko do przełączania blokady uśpienia.")
                        .font(.brand(size: 9.5, weight: .medium))
                        .foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 7) {
                Spacer()
                Button("Nie teraz") {
                    model.cancelSleepConfiguration()
                }
                .buttonStyle(PanelButtonStyle())

                Button("Kontynuuj") {
                    model.confirmSleepConfiguration()
                }
                .buttonStyle(ActionButtonStyle())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

private struct RateReadout: View {
    let label: String
    let value: String
    let average: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(label)
                    .font(.brand(size: 10).weight(.bold))
                    .tracking(0.7)
                    .foregroundStyle(Palette.muted)
            }
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.brand(size: 11, weight: .bold))
                Text(value)
                    .font(.brand(size: 17).weight(.bold))
                    .monospacedDigit()
            }
            .foregroundStyle(Palette.ink)
            Text("Śr. 5 s \(average)")
                .font(.brand(size: 11))
                .foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SystemMetric: View {
    let title: String
    let value: String
    let detail: String
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.brand(size: 10).weight(.bold))
                    .tracking(0.7)
                    .foregroundStyle(Palette.muted)
                Spacer()
                Text(value)
                    .font(.brand(size: 15).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Palette.line.opacity(0.55))
                    Capsule()
                        .fill(Palette.metric)
                        .frame(width: max(4, geometry.size.width * min(max(progress, 0), 1)))
                }
            }
            .frame(height: 4)
            Text(detail)
                .font(.brand(size: 10.5))
                .foregroundStyle(Palette.muted)
                .monospacedDigit()
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Palette.line, lineWidth: 1)
        }
    }
}

private struct InstrumentDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.ink.opacity(0.39))
            .frame(height: 0.6)
            .padding(.horizontal, 14)
    }
}

private struct InlineNavigationLabel: View {
    let title: String
    var backwards: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if backwards {
                Image(systemName: "chevron.left")
            }
            Text(title)
            if !backwards {
                Image(systemName: "chevron.right")
            }
        }
        .font(.brand(size: 9.5, weight: .bold))
        .tracking(0.45)
    }
}

private struct InlineActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? Palette.strong.opacity(0.65) : Palette.strong)
            .padding(.horizontal, 3)
            .frame(height: 22)
    }
}

private struct PanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.brand(size: 10, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(
                configuration.isPressed ? Palette.line : Palette.surface,
                in: Capsule()
            )
            .overlay {
                Capsule()
                    .stroke(Palette.line, lineWidth: 0.5)
            }
    }
}

private struct PanelSwitchRow: View {
    let title: String
    let subtitle: String
    let symbol: String
    let isOn: Bool
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.brand(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.strong)
                    .frame(width: 21)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.brand(size: 14).weight(.bold))
                        .foregroundStyle(Palette.ink)
                    Text(subtitle)
                        .font(.brand(size: 11.5))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }

                Spacer()
                MiniSwitch(isOn: isOn)
            }
            .padding(.horizontal, 18)
            .frame(height: 51)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1)
    }
}

private struct MiniSwitch: View {
    let isOn: Bool

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? Palette.action : Palette.line)
                .frame(width: 43, height: 25)
            Circle()
                .fill(Palette.surface)
                .frame(width: 19, height: 19)
                .padding(3)
        }
    }
}

private struct ConfigureSleepRow: View {
    @ObservedObject var model: PulseModel

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "lock.shield")
                .font(.brand(size: 14, weight: .semibold))
                .foregroundStyle(Palette.strong)
                .frame(width: 21)
            VStack(alignment: .leading, spacing: 4) {
                Text("Sterowanie sleep")
                    .font(.brand(size: 14).weight(.bold))
                    .foregroundStyle(Palette.ink)
                Text("Wymaga jednej zgody administratora")
                    .font(.brand(size: 11.5))
                    .foregroundStyle(Palette.muted)
            }
            Spacer()
            Button("Skonfiguruj") {
                model.requestSleepConfiguration()
            }
            .buttonStyle(ActionButtonStyle())
            .disabled(model.isWorking)
        }
        .padding(.horizontal, 18)
        .frame(height: 51)
    }
}

private struct BannerView: View {
    let banner: MessageBanner
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: banner.kind == .success ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(banner.kind == .success ? Palette.strong : Palette.warning)
            Text(banner.text)
                .font(.brand(size: 11))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(4)
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .help("Zamknij komunikat")
            .accessibilityLabel("Zamknij komunikat")
        }
        .padding(12)
        .background(PulseTheme.selected.foundation, in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).stroke(Palette.line) }
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
    }
}

private struct ActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.brand(size: 11, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Palette.soft, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(Palette.action.opacity(0.18), lineWidth: 0.5)
            }
    }
}

private struct WeatherSourceButtonStyle: ButtonStyle {
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.brand(size: 9.5, weight: .semibold))
            .foregroundStyle(active ? Palette.strong : Palette.muted)
            .padding(.horizontal, 7)
            .frame(height: 25)
            .background(
                active ? Palette.soft : configuration.isPressed ? Palette.surface : Color.clear,
                in: Capsule()
            )
    }
}

private final class RateStatusView: NSView {
    private static let statusFontSize: CGFloat = 10.5
    private static let minimumFontSize: CGFloat = 8.1
    private static let statusFont = NSFont.monospacedDigitSystemFont(ofSize: statusFontSize, weight: .semibold)
    static let statusWidth: CGFloat = ceil(
        ("999 MB/s" as NSString).size(withAttributes: [.font: statusFont]).width + 3
    )

    var upload = "0 KB/s" {
        didSet { needsDisplay = true }
    }
    var download = "0 KB/s" {
        didSet { needsDisplay = true }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        upload.draw(
            in: NSRect(x: 0, y: bounds.height / 2 - 0.5, width: bounds.width, height: 12),
            withAttributes: attributes(for: upload, paragraph: paragraph)
        )
        download.draw(
            in: NSRect(x: 0, y: bounds.height / 2 - 11, width: bounds.width, height: 12),
            withAttributes: attributes(for: download, paragraph: paragraph)
        )
    }

    private func attributes(for value: String, paragraph: NSParagraphStyle) -> [NSAttributedString.Key: Any] {
        let naturalWidth = (value as NSString).size(withAttributes: [.font: Self.statusFont]).width
        let availableWidth = max(1, bounds.width - 2)
        let scaledSize = min(
            Self.statusFontSize,
            max(Self.minimumFontSize, Self.statusFontSize * availableWidth / max(naturalWidth, 1))
        )
        return [
            .font: NSFont.monospacedDigitSystemFont(ofSize: scaledSize, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph
        ]
    }
}

private final class PopoverDelegate: NSObject, NSPopoverDelegate {
    let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func popoverDidClose(_ notification: Notification) {
        onClose()
    }
}

private final class SingleInstanceGuard {
    private var descriptor: Int32 = -1

    func acquire() -> Bool {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("app.szlauch.macos.instance-v2.lock")
            .path
        descriptor = Darwin.open(path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { return false }
        guard applyLock(type: Int16(F_WRLCK)) else {
            Darwin.close(descriptor)
            descriptor = -1
            return false
        }
        return true
    }

    deinit {
        guard descriptor >= 0 else { return }
        _ = applyLock(type: Int16(F_UNLCK))
        Darwin.close(descriptor)
    }

    private func applyLock(type: Int16) -> Bool {
        var lock = Darwin.flock()
        lock.l_type = type
        lock.l_whence = Int16(SEEK_SET)
        lock.l_start = 0
        lock.l_len = 0
        lock.l_pid = 0
        return Darwin.fcntl(descriptor, F_SETLK, &lock) != -1
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let popoverMenuBarGap: CGFloat = 1
    private static let firstRunPresentedKey = "onboarding-v1.presented-panel"

    private lazy var model = PulseModel()
    private let statusView = RateStatusView()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem!
    private var popoverDelegate: PopoverDelegate!
    private var previewWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()
    private var currentNetwork = NetworkState.initial
    private var currentWiFi = WiFiState.initial
    private var instanceGuard: SingleInstanceGuard?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if !RuntimeMode.isPreview, CommandLine.arguments.contains("--unregister-login") {
            try? SMAppService.mainApp.unregister()
            NSApp.terminate(nil)
            return
        }
        if !RuntimeMode.isPreview, CommandLine.arguments.contains("--register-login") {
            try? SMAppService.mainApp.register()
            NSApp.terminate(nil)
            return
        }

        if !RuntimeMode.isPreview {
            let guardHandle = SingleInstanceGuard()
            guard guardHandle.acquire() else {
                let ownPID = ProcessInfo.processInfo.processIdentifier
                if let identifier = Bundle.main.bundleIdentifier,
                   let existing = NSRunningApplication
                    .runningApplications(withBundleIdentifier: identifier)
                    .first(where: { $0.processIdentifier != ownPID }) {
                    existing.activate(options: [.activateIgnoringOtherApps])
                }
                NSApp.terminate(nil)
                return
            }
            instanceGuard = guardHandle
            LegacySettingsMigration.run()
            RetiredQuotaCleanup.run()
            AppearanceDefaultsMigration.run()
        }

        makeStatusItem()
        makePopover()
        connectModel()
        model.start()

        if let cityArgument = CommandLine.arguments.first(where: { $0.hasPrefix("--preview-city=") }) {
            let city = String(cityArgument.dropFirst("--preview-city=".count))
            model.searchWeather(city)
            if CommandLine.arguments.contains("--preview-return-location") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    self?.model.useDeviceLocation()
                }
            }
        }
        if CommandLine.arguments.contains("--wifi-details") {
            model.toggleWiFiDetails()
        } else if CommandLine.arguments.contains("--traffic-details") {
            model.toggleTrafficDetails()
        } else if CommandLine.arguments.contains("--system-details") {
            model.toggleSystemDetails()
        } else if CommandLine.arguments.contains("--hotspot-details") {
            model.toggleHotspotDetails()
        } else if CommandLine.arguments.contains("--weather-details") {
            model.toggleWeatherDetails()
        }
        if CommandLine.arguments.contains("--preview-sleep-prompt") {
            model.requestSleepConfiguration()
        }

        if CommandLine.arguments.contains("--preview-window") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self else { return }
                self.showPreviewWindow()
                if CommandLine.arguments.contains("--preview-wifi-foreground") {
                    self.model.toggleWiFiDetails()
                }
            }
        } else if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.showPopover()
            }
        } else if !UserDefaults.standard.bool(forKey: Self.firstRunPresentedKey) {
            UserDefaults.standard.set(true, forKey: Self.firstRunPresentedKey)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.showPopover()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard instanceGuard != nil else { return }
        model.prepareForTermination()
    }

    private func makeStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: RateStatusView.statusWidth)
        guard let button = statusItem.button else { return }
        button.title = ""
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp])
        button.toolTip = "Szlauch: wysyłanie u góry, pobieranie na dole"

        statusView.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(statusView)
        NSLayoutConstraint.activate([
            statusView.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            statusView.trailingAnchor.constraint(equalTo: button.trailingAnchor),
            statusView.topAnchor.constraint(equalTo: button.topAnchor),
            statusView.bottomAnchor.constraint(equalTo: button.bottomAnchor)
        ])
    }

    private func makePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = PanelLayout.popoverSize
        popoverDelegate = PopoverDelegate { [weak self] in
            self?.statusItem.button?.highlight(false)
            self?.popover.contentViewController = nil
            self?.model.panelDidClose()
        }
        popover.delegate = popoverDelegate
    }

    private func connectModel() {
        model.$network
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.currentNetwork = state
                self.statusView.upload = RateFormatter.menu(state.instantUpload, unit: self.model.rateUnit)
                self.statusView.download = RateFormatter.menu(state.instantDownload, unit: self.model.rateUnit)
                self.refreshStatusToolTip()
            }
            .store(in: &cancellables)

        model.$rateUnit
            .receive(on: RunLoop.main)
            .sink { [weak self] unit in
                guard let self else { return }
                self.statusView.upload = RateFormatter.menu(self.currentNetwork.instantUpload, unit: unit)
                self.statusView.download = RateFormatter.menu(self.currentNetwork.instantDownload, unit: unit)
                self.refreshStatusToolTip()
            }
            .store(in: &cancellables)

        model.$wifi
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.currentWiFi = state
                self.refreshStatusToolTip()
            }
            .store(in: &cancellables)

    }

    private func refreshStatusToolTip() {
        let upload = RateFormatter.detailed(currentNetwork.instantUpload, unit: model.rateUnit)
        let download = RateFormatter.detailed(currentNetwork.instantDownload, unit: model.rateUnit)
        let description = "Góra: wysyłanie \(upload)\nDół: pobieranie \(download)"
        statusItem.button?.toolTip = "\(currentWiFi.toolTip)\n\(description)"
        statusItem.button?.setAccessibilityLabel("Szlauch. Wysyłanie \(upload). Pobieranie \(download).")
    }

    @objc private func statusItemClicked(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        showPopover()
    }

    private func showPopover() {
        guard let button = statusItem.button, !popover.isShown else { return }
        model.panelDidOpen()
        let controller = NSHostingController(rootView: SzlauchPanel(model: model))
        controller.view.appearance = NSAppearance(named: .darkAqua)
        popover.contentViewController = controller
        NSApp.activate(ignoringOtherApps: true)
        button.highlight(true)
        popover.show(relativeTo: popoverAnchorRect(for: button), of: button, preferredEdge: .minY)
        DispatchQueue.main.async { [weak self] in
            self?.positionPopoverBelowMenuBar()
        }
    }

    private func popoverAnchorRect(for button: NSStatusBarButton) -> NSRect {
        NSRect(
            x: button.bounds.midX - 1,
            y: button.bounds.minY,
            width: 2,
            height: 1
        )
    }

    private func positionPopoverBelowMenuBar() {
        guard popover.isShown,
              let popoverWindow = popover.contentViewController?.view.window,
              let statusWindow = statusItem.button?.window else { return }

        let requestedTop = statusWindow.frame.minY - Self.popoverMenuBarGap
        var origin = popoverWindow.frame.origin
        origin.y += requestedTop - popoverWindow.frame.maxY
        popoverWindow.setFrameOrigin(origin)
    }

    private func showPreviewWindow() {
        guard previewWindow == nil else { return }
        model.panelDidOpen()
        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: PanelLayout.width,
                height: PanelLayout.height
            ),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Szlauch"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        let hostingView = NSHostingView(rootView: SzlauchPanel(model: model))
        hostingView.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hostingView
        window.center()
        window.makeKeyAndOrderFront(nil)
        previewWindow = window
        NSApp.activate(ignoringOtherApps: true)
    }
}


private extension PulseModel {
    static func snapshotFixture(_ screen: String) -> PulseModel {
        let model = PulseModel()
        let now = Date()
        let downloads: [Double] = [12, 10.1, 11.6, 8, 8.6, 7.1, 9.8, 8.4, 10.1, 12.8, 11.3,
                                   14, 14.8, 13.2, 16, 18.4, 13, 14.6, 12.1, 14.4, 15, 13.1,
                                   15.9, 14, 16.3, 10, 11.5, 19, 16.2, 15.8, 17].map { $0 * 1_000_000 }
        let uploads = downloads.indices.map { index in
            index == 30 ? 2_310_000.0 : 1_800_000 + sin(Double(index) * 0.91) * 720_000
        }
        // Deterministic test traffic for a dashboard that has been open for 30 seconds.
        let busy = screen == "dashboard-busy"
        let factor = busy ? 75.0 : 1.0
        let samples = (0...150).map { index -> TrafficChartSample in
            let i = index / 5
            let t = Double(index % 5) / 5
            let jitter = index % 5 == 0 ? 0 : Double((index * 37) % 17 - 8) * 112_000
            let down = downloads[i] + (downloads[min(30, i + 1)] - downloads[i]) * t + jitter
            let up = uploads[i] + (uploads[min(30, i + 1)] - uploads[i]) * t - jitter / 4
            return TrafficChartSample(timestamp: now.addingTimeInterval(Double(index - 150) / 5),
                                      download: down * factor, upload: up * factor)
        }
        model.network = NetworkState(
            interfaceName: "en0", monitoredInterfaces: ["en0"], displayName: "Wi-Fi", address: "192.0.2.10",
            instantUpload: 2_310_000 * factor, instantDownload: 17_000_000 * factor,
            recentRates: samples, isConnected: true
        )
        model.wifi = WiFiState(connection: .connected, interfaceName: "en0", networkName: "Studio", rssi: -48)
        let names = ["Xcode", "Safari", "WindowServer", "Szlauch", "node", "Finder", "Mail", "Terminal"]
        let processes = names.enumerated().map { index, name in
            ProcessUsage(id: name, name: name, cpu: Double(62 - index * 8), memoryBytes: UInt64(8 - index) * 450_000_000)
        }
        model.system = SystemState(
            cpuUsage: 0.31, memoryUsed: 20_000_000_000, memoryTotal: 34_359_738_368,
            coreUsages: [0.52, 0.66, 0.44, 0.71, 0.11, 0.08, 0.19, 0.32, 0.08, 0.05, 0.11, 0.09],
            cpuProcesses: processes, memoryProcesses: processes
        )
        var buckets: [TrafficBucket] = []
        for index in 0..<7 {
            var bucket = TrafficBucket(minute: Calendar.current.startOfDay(for: now).addingTimeInterval(Double(-index) * 86400))
            bucket.add(download: UInt64(720_000_000 + index * 320_000_000), upload: UInt64(45_000_000 + index * 8_000_000), route: .hotspot)
            if index == 0 { bucket.add(download: 5_300_000_000, upload: 450_000_000, route: .wifi) }
            buckets.append(bucket)
        }
        var recent = TrafficBucket(minute: Calendar.current.dateInterval(of: .minute, for: now)!.start)
        recent.add(download: 684_000_000, upload: 68_400_000, route: .wifi)
        buckets.append(recent)
        model.trafficHistory = TrafficHistoryState(buckets: buckets)
        model.trafficRateHistory = TrafficRateHistoryState(samples: (0..<180).map { index in
            TrafficRateSample(timestamp: now.addingTimeInterval(Double(index - 179) * 5),
                              download: downloads[index % downloads.count], upload: uploads[index % uploads.count])
        })
        model.connectionCost = .standard
        model.sleep = SleepState(mode: .disabled, configured: true)
        model.vpn = VPNState(mode: .connected, serviceID: nil, serviceName: "Studio")
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let firstHour = Calendar.current.dateInterval(of: .hour, for: now)!.end
        let hours = (0..<24).map { index in
            let date = firstHour.addingTimeInterval(Double(index) * 3600)
            return ForecastHour(
                time: formatter.string(from: date), date: date, temperature: Double(6 + index % 5),
                precipitationProbability: index < 4 ? 70 : 15, precipitation: index < 4 ? 0.8 : 0,
                windSpeed: 18, windGusts: 36, weatherCode: index < 4 ? 61 : 2
            )
        }
        model.weather = WeatherState(
            mode: .ready, place: WeatherPlace(name: "Warszawa", latitude: 52.23, longitude: 21.01, usesDeviceLocation: false),
            temperature: 6, apparentTemperature: 3, weatherCode: 61, windSpeed: 18, windGusts: 36,
            precipitation: 0.3, hours: hours, outlook: WeatherService.outlook(for: hours, source: .openMeteo), source: .openMeteo
        )
        model.weather.fetchedAt = now
        model.airQuality = AirQualitySnapshot(europeanAQI: 31, pm25: 8.7, pm10: 12, uvIndex: 2)
        model.trafficDetailsShown = screen == "traffic"
        model.systemDetailsShown = screen == "processes" || screen == "memory"
        model.processSort = screen == "memory" ? .memory : .cpu
        model.weatherDetailsShown = screen.hasPrefix("weather")
        model.hotspotDetailsShown = screen == "hotspot"
        model.wifiDetailsShown = screen == "wifi"
        model.personalHotspotName = "Mój iPhone"
        if busy {
            model.rateUnit = .kilobytes
            model.connectionCost = .metered
            model.wifi = WiFiState(connection: .connected, interfaceName: "en0",
                                   networkName: "Studio-testowa-siec-bezprzewodowa", rssi: -82)
            model.vpn = VPNState(mode: .connected, serviceID: nil, serviceName: "Studio testowe Warszawa")
        } else if screen == "dashboard-idle" {
            model.vpn = VPNState(mode: .unavailable, serviceID: nil, serviceName: nil)
            model.network = .initial
            model.wifi = WiFiState(connection: .poweredOff, interfaceName: nil, networkName: nil, rssi: nil)
            model.weather = .needsLocation
            model.sleep = SleepState(mode: .disabled, configured: false)
        }
        if screen == "weather-loading" {
            model.weather = .loading(source: .openMeteo)
            model.airQuality = nil
        }
        return model
    }
}

@MainActor
private func renderNativeControls<Content: View>(_ content: Content, size: NSSize) -> CGImage? {
    let view = NSHostingView(rootView: content.environment(\.displayScale, 2))
    view.appearance = NSAppearance(named: .darkAqua)
    view.frame = NSRect(origin: .zero, size: size)
    view.layoutSubtreeIfNeeded()
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2),
        pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { return nil }
    bitmap.size = view.bounds.size
    view.cacheDisplay(in: view.bounds, to: bitmap)
    return bitmap.cgImage
}

@MainActor
private func renderPanelSnapshots(to directory: String) throws {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let destination = URL(fileURLWithPath: directory, isDirectory: true)
    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
    for screen in ["dashboard", "traffic", "processes", "memory", "weather", "hotspot", "wifi", "weather-loading",
                   "dashboard-busy", "dashboard-idle"] {
        let panel = SzlauchPanel(model: .snapshotFixture(screen))
        let image: CGImage?
        if CommandLine.arguments.contains("--native-controls") {
            image = renderNativeControls(panel, size: PanelLayout.popoverSize)
        } else {
            let renderer = ImageRenderer(content: panel)
            renderer.scale = 2
            image = renderer.cgImage
        }
        guard let cgImage = image,
              let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
            throw NSError(domain: "SzlauchSnapshot", code: 1)
        }
        try png.write(to: destination.appendingPathComponent("\(screen).png"))
        print("\(screen): \(cgImage.width)x\(cgImage.height), fixture data, opaque QA surface")
    }
}

BrandFonts.register()

if let index = CommandLine.arguments.firstIndex(of: "--snapshot") {
    guard CommandLine.arguments.indices.contains(index + 1) else { exit(2) }
    do {
        try MainActor.assumeIsolated { try renderPanelSnapshots(to: CommandLine.arguments[index + 1]) }
        exit(0)
    } catch {
        print("Snapshot failed: \(error)")
        exit(1)
    }
}

if CommandLine.arguments.contains("--self-test-fonts") {
    let failures = BrandFonts.selfTestFailures(requireBundled: CommandLine.arguments.contains("--require-brand-fonts"))
    failures.forEach { print($0) }
    print(failures.isEmpty ? "Font tests passed" : "Font tests failed")
    exit(failures.isEmpty ? 0 : 1)
}

if CommandLine.arguments.contains("--self-test-command-runner") {
    let failures = CommandRunner.selfTestFailures()
    failures.forEach { print($0) }
    print(failures.isEmpty ? "Command runner tests passed" : "Command runner tests failed")
    exit(failures.isEmpty ? 0 : 1)
}

if CommandLine.arguments.contains("--self-test-vpn") {
    let failures = VPNService.selfTestFailures()
    if failures.isEmpty {
        print("VPN self-test: OK (7 przypadków)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("VPN self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-sleep") {
    let failures = SleepService.selfTestFailures()
    if failures.isEmpty {
        print("Sleep self-test: OK (3 przypadki)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Sleep self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-rate-format") {
    let failures = RateFormatter.selfTestFailures()
    if failures.isEmpty {
        print("Rate format self-test: OK (stała jednostka)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Rate format self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-network") {
    let failures = NetworkProbe.selfTestFailures()
    if failures.isEmpty {
        print("Network self-test: OK (łącza fizyczne bez podwójnego VPN)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Network self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-hotspot-history") {
    let failures = TrafficHistoryStore.selfTestFailures()
    if failures.isEmpty {
        print("Hotspot history self-test: OK (dzienne sumy, retencja i reset)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Hotspot history self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-personal-hotspot") {
    let failures = PersonalHotspotStore.selfTestFailures()
    if failures.isEmpty {
        print("Personal hotspot self-test: OK (zapamiętywana nazwa telefonu)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Personal hotspot self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-wifi-selection") {
    let failures = WiFiIdentity.selfTestFailures() + WiFiSettingsDestination.selfTestFailures() + WiFiProbe.selfTestFailures()
    if failures.isEmpty {
        print("Wi-Fi selection self-test: OK (aktywna sieć, nazwy SSID i panel ustawień)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Wi-Fi selection self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-navigation") {
    let failures = PulseModel.navigationSelfTestFailures()
    if failures.isEmpty {
        print("Navigation self-test: OK (pasywny powrót, pogoda zachowana)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Navigation self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-weather") {
    let failures = AirQualitySnapshot.selfTestFailures() + WeatherService.selfTestFailures()
    if failures.isEmpty {
        print("Weather self-test: OK (jakość powietrza i format PM2.5)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Weather self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-runtime") {
    let failures = RuntimeMode.selfTestFailures()
    if failures.isEmpty {
        print("Runtime self-test: OK (podgląd nie zapisuje transferu)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Runtime self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-theme") {
    let failures = PulseTheme.selfTestFailures() + AppearanceDefaultsMigration.selfTestFailures()
    if failures.isEmpty {
        print("Theme self-test: OK (palety, ciemny kontrast i startowa opacity 100%)")
        exit(EXIT_SUCCESS)
    }
    failures.forEach { FileHandle.standardError.write(Data("Theme self-test: \($0)\n".utf8)) }
    exit(EXIT_FAILURE)
}

if CommandLine.arguments.contains("--self-test-regression") {
    let failures = RegressionTests.failures()
    failures.forEach { print($0) }
    print(failures.isEmpty ? "Regression tests passed" : "Regression tests failed")
    exit(failures.isEmpty ? 0 : 1)
}

if CommandLine.arguments.contains(where: { $0.hasPrefix("--self-test-") }) {
    print("Unknown self-test")
    exit(2)
}

let application = NSApplication.shared
private let delegate = AppDelegate()
application.delegate = delegate
application.run()
