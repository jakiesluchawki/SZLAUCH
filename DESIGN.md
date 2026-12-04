# Szlauch Design Guide

## Layout

- A 316 x 350 pt window with a 36 pt header and 14 pt side insets.
  The dashboard header holds the wordmark, local date and settings. The
  weather row opens system Weather from the icon or temperature; place
  name and forecast text open the internal forecast.
- Keep download on the left, upload on the right, and both on one linear
  30-second plot. Match the arrows, labels and endpoint dots. Leave gaps
  blank. Group Wi-Fi and today's hotspot together below the plot, followed
  by thin CPU/RAM meters and local controls.
- One matte surface across all routes. Use hairlines and spacing, never
  reflective contours, glows, glossy fills or stacks of outlined cards.
- Each detail has a fixed header with a back action (`Wróć`), its title
  and a shortcut to related metrics where available. In every detail,
  including the forecast, passive clicks return home. The return target
  sits behind fields, menus, range controls and buttons. Don't attach a
  dismiss gesture above a text editor. In particular a second click at
  the forecast entry coordinates must return to the dashboard.
- The expanded Wi-Fi view keeps a single compact `Hotspot osobisty` shortcut
  above nearby networks; configuring a phone is a one-time inline edit, not a
  settings page.
- The current SSID is a selected state, not a connection action. Selecting it
  never asks for a password; the Wi-Fi glyph is the compact shortcut to the
  native macOS Wi-Fi settings pane.

## Information Language

- `Cały Mac` identifies rates aggregated over physical external
  interfaces such as Wi-Fi or Ethernet.
- `VPN lokalny` is reserved for a WireGuard service controlled on this Mac.
  A router-side tunnel may affect transfer but is not a local toggle.
- `Nie usypiaj` describes the active prevention action, rather than suggesting
  that sleep itself is enabled.
- `Hotspot` reports today's measured metered traffic without implying a plan
  limit; its inline history shows downloaded and uploaded values by day.
- `Hotspot osobisty` is a saved connection shortcut, distinct from measured
  hotspot traffic and honest about whether the phone is currently available.
- Transfer readouts retain one spatial order in every view: download first,
  upload second.

## Type And Contrast

- Use Romie Regular for the 20 pt wordmark and 17 pt detail headings.
  Use Roobert for text, scales and readings, including 25 pt bold rates.
- Font binaries are ignored local build inputs, not public source assets.
  System sans fallback is intentional for source builds without fonts.
- The smallest status and axis labels use 9 pt. Main readouts separate
  a large value from its quiet unit. Long VPN labels have a tooltip.
- The instrument panel always uses its authored dark appearance, even when
  macOS is in Light Mode; system appearance must never turn labels black on
  the dark Zgrywa palettes.
- Text uses near-white ink and muted supporting colors; weather glyphs retain
  a contrasting native foreground. Data traces use a sufficiently
  visible stroke even while the panel tint is personalised.
- Window opacity has a readability floor of 62 percent.

## Color

- The user cycles three authored palettes; never generate random combinations:
  `Zatoka` (`#16171B`, `#19212C`, `#93E0C8`) is the default for new users,
  with periwinkle download and coral upload. Preserve existing choices of
  `Śliwka` (`#19171C`, `#302336`, `#CEBAF9`) or `Mech` (`#171A16`, `#1C2A20`, `#B6DB89`).
- `strong`, `action` and metric fills derive from each palette accent.
- Transfer preserves semantic temperature: download is a cool blue/teal trace
  and upload is a warm coral trace in every palette.
- Warning and failure states use stable high-contrast warm colors so that
  personalisation does not blur meaning.

## Motion And Control

- View transitions use a calm 220 ms eased dissolve without shifting the
  complete surface vertically. The popover remains a fixed 316 x 350 pt
  surface in every state, so opening details cannot move its frame or arrow.
- Selection changes inside a detail view use a shorter 160 ms ease-out
  response rather than reading as navigation.
- Weather remains on the dashboard and in its own forecast state; analytical
  details omit the repeated weather summary to fit the fixed instrument frame.
- Weather detail groups four time columns above the current conditions:
  apparent temperature appears only when meaningfully different, while
  wind/gusts, precipitation and air quality receive semantic color only when
  noteworthy. Forecast providers live in one compact source menu.
- Long analytical content scrolls inside the fixed middle area while the
  header remains stationary.
- Utility actions live in a small gear menu after the date; they
  never compete with measurements at the bottom of the panel.
- Choose a named palette in the gear menu or click `Szlauch` to rotate.
  Horizontal dragging changes intensity and vertical dragging changes
  panel opacity. The preview remembers its own appearance independently.
- A new installation and the first launch after the contrast migration start
  at 100 percent window opacity. Later user adjustments remain persistent.
- System authorization is requested only at the point of action, with plain
  language before the sleep permission dialog and a visible removal command.

## Detail Density

- Transfer details give the linear chart 92 pt, five Y levels and stable units.
  The dashboard uses three Y levels, with the unit shown beside both rates.
- Keep the axis gutter fixed. Scroll the visible 30-second trace with up to
  ten rolling one-second readings per second. Interpolate between measured
  points without overshoot, not across gaps. Respect Reduce Motion.
  The 15-minute and hour views retain one-second samples. The day chart
  draws five-minute averages as steps, not instantaneous readings.
- System uses a full-width ranking with Processor/Memory tabs, explicit entry
  from each dashboard metric, eight processes and thin per-core meters.
- Hotspot has a dedicated seven-day table, without repeated Wi-Fi/CPU cards.
  Reset starts a separate hotspot display baseline, never deletes whole-Mac data.
- Unknown rainfall/AQI stays unknown. Stale forecasts are identified, and
  rain intervals retain each provider's preceding/next-hour semantics.
- Readouts update without rolling-number animations. Reduce Motion disables
  navigation animation; Reduce Transparency uses an opaque panel surface.
- Errors are dismissible overlays and cannot change the panel's route or size.

## Visual Verification

`--snapshot <directory>` renders fixture-based layouts without polling, saving
measurements or changing connections. Include the busy and idle dashboards.
The portable renderer uses an opaque surface and embeds native switch images.
Add `--native-controls` to capture the entire view via AppKit instead.
Run `--self-test-panel --preview-window` in a macOS GUI session to test real
clicks sent to an offscreen fixture, including the search editor. Neither
check replaces live hardware, scrolling and menu-bar positioning checks.
