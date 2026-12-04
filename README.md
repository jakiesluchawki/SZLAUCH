# Szlauch

Lekka aplikacja menu bar dla macOS. Pokazuje bieżące tempo wysyłania i pobierania na zewnętrznych łączach Maca, a po kliknięciu otwiera panel z metrykami pracy oraz szybkimi przełącznikami.

## Instalacja z DMG

1. Pobierz najnowszy plik `Szlauch-*.dmg` z sekcji GitHub Releases.
2. Otwórz obraz i przeciągnij `Szlauch.app` do `Applications`.
3. Uruchom `Szlauch` z folderu `Applications`.

Oficjalne wydania są podpisane certyfikatem `Developer ID Application` i
notaryzowane przez Apple, dlatego nie wymagają obchodzenia zabezpieczeń
Gatekeepera. Pobieraj aplikację tylko z wydania opublikowanego w tym
repozytorium.

Aktualizacja z wcześniejszego prototypu `Pulse Bar` jednorazowo przenosi lokalne ustawienia, wybrany profil VPN i historię transferu do aplikacji `Szlauch`.

## Funkcje

- Dwie linie transferu w menu barze jak w iStat: upload u góry, download pod spodem, z ostatniej pełnej 1-sekundowej próbki; jednostka nie przeskakuje przy zmianie ruchu.
- Matowy panel 316 × 350 pkt bez refleksów i świecących obramowań. Wykresy korzystają z płaskich linii, a odczyty z cyfr o stałej szerokości.
- Ciemny kontrast panelu pozostaje czytelny także przy jasnym trybie macOS;
  pierwsze uruchomienie zaczyna od 100% opacity, którą można później zmniejszyć
  pionowym gestem na nazwie `Szlauch`.
- Stały rozmiar panelu: szczegóły przenikają w miejscu, bez resize'u okna ani przeskoku strzałki przy kliknięciu.
- Dyskretna zębatka obok daty grupuje ustawienia użytkowe, w tym start przy logowaniu i zakończenie aplikacji, bez zajmowania miejsca pod danymi.
- Przy pierwszym uruchomieniu panel otwiera się raz automatycznie, aby potwierdzić, że aplikacja menu bar działa mimo braku ikony w Docku.
- Kliknięcie napisu `Szlauch` lub wybór `Paleta` w menu zębatki przełącza między trzema paletami: `Zatoka` (domyślna), `Śliwka` i `Mech`. Pobieranie pozostaje chłodne, a wysyłanie ciepłe. Przeciągnięcie nazwy w lewo lub prawo reguluje intensywność koloru, a w górę lub dół przezroczystość całego okna.
- Odczyt sumy aktywnych fizycznych łączy Maca i lokalnego IPv4 bez zewnętrznych usług; panel oznacza ten odczyt jako `Cały Mac` i pokazuje mierzone interfejsy w podpowiedzi, więc Wi-Fi nie jest mylone ze źródłem wszystkich danych. VPN działający na routerze jest widoczny normalnie jako ruch Wi-Fi/Ethernet.
- Panel i pasek pokazują ten sam bieżący odczyt. Na pasku wysyłanie jest u góry, a pobieranie na dole. Podpowiedź wskazuje oba kierunki.
- Wykres `Oscylograf` pokazuje pobieranie i wysyłanie z ostatnich 30 sekund na wspólnej skali. Na otwartym ekranie głównym odświeża się do 10 razy na sekundę. Każdy punkt pokazuje prędkość z ostatniej sekundy. Dodatkowe odczyty nie zwiększają liczników ruchu. Przerwy w pomiarze pozostają puste.
- Kliknięcie transferu otwiera wykres. `15 min` i `1 h` pokazują nowe próbki co sekundę. Starsze próbki pięciosekundowe zachowują swoją wagę w średniej. Znak `≈` oznacza oszacowanie ruchu z części pierwszej minuty, ponieważ historia bajtów ma rozdzielczość minutową. `Dziś` pokazuje średnie z kolejnych pięciu minut, w tym z bieżącego przedziału, maksima tych średnich i bilans całego Maca. W panelu pobieranie jest po lewej, a wysyłanie po prawej. Jednostka jest stała dla panelu i paska: domyślnie `MB/s` (megabajty), alternatywnie `Mb/s` (megabity) lub `KB/s`.
- Panel pokazuje rzeczywisty stan Wi-Fi, sygnalizuje słaby zasięg i pozwala wybrać sieć z przewijanej listy pobliskich SSID; aktywna sieć jest oznaczona i nie uruchamia ponownego łączenia ani formularza hasła. Przy zmianie sieci Szlauch najpierw korzysta z danych zapamiętanych przez macOS, a o hasło pyta dopiero wtedy, gdy system naprawdę go potrzebuje. Kliknięcie ikony Wi-Fi otwiera bezpośrednio zakładkę Wi-Fi w Ustawieniach systemowych.
- Po kliknięciu nazwy Wi-Fi można raz ustawić osobisty hotspot telefonu i później przełączać się na niego jednym kliknięciem, bez ręcznego szukania go w Ustawieniach. Szlauch próbuje najpierw sieci zapamiętanej w macOS, a następnie wyszukuje wskazany SSID także jako ukryty. Przy ustawianiu skrótu Szlauch może podpowiedzieć nazwę aktywnego kosztownego Wi-Fi. Zapisuje ją dopiero po kliknięciu `Zapisz`.
- Przy pierwszym otwarciu listy sieci aplikacja sama wywołuje systemową zgodę wymaganą przez macOS do odczytu nazw sieci, a gdy zgoda wymaga ręcznej zmiany, prowadzi bezpośrednio do `Usług lokalizacji`.
- Kompaktowe użycie CPU i pamięci RAM; kliknięcie rozwija smukły wykres rdzeni oraz osiem procesów zużywających najwięcej CPU/RAM w czytelnej tabeli z zakładkami `Procesor` i `Pamięć`.
- W nagłówku szczegółów kliknij odczyt transferu, aby przejść z procesów do wykresu. Kliknięcie CPU/RAM na wykresie prowadzi z powrotem do procesów.
- Kliknięcie dowolnego miejsca poza kontrolkami w prognozie, sieciach, transferze, procesach i historii hotspotu wraca do głównego ekranu. Działa też przycisk `Wróć`. W głównym panelu temperatura i ikona pogody uruchamiają systemową Pogodę; nazwa miasta i opis otwierają prognozę w Szlauchu.
- Data według lokalnej strefy czasowej Maca jest widoczna w nagłówku obok nazwy aplikacji, również podczas pobierania prognozy. Pogoda domyślnie dla lokalizacji Maca, z możliwością wyszukania innej miejscowości; pasek pozostaje oszczędny i pokazuje transfer.
- Prognoza z czterema kolumnami w skali `4 H`, `12 H` lub `24 H` (co 1, 3 lub 6 godzin), zmianą miejscowości i powrotem do bieżącej lokalizacji.
- Temperaturę odczuwalną widać tylko wtedy, gdy różni się od bieżącej o co najmniej 2°C. Kolor wyróżnia silny wiatr, większe opady i gorszą jakość powietrza.
- Trzy darmowe źródła prognozy bez kluczy są zebrane w jednym menu `Model`: automatyczny wybór Open-Meteo, europejski model DWD ICON oraz niezależny MET Norway.
- Wiersz `Hotspot` pokazuje pobieranie i wysyłanie na połączeniach oznaczonych przez macOS jako kosztowne. Kliknięcie wiersza rozwija historię ostatnich siedmiu dni z porównaniem dziennego pobierania; historia jest przechowywana lokalnie przez 31 dni. `Wyzeruj` rozpoczyna pomiar hotspotu od nowa i nie kasuje bilansu Maca.
- Włączanie i wyłączanie własnego, zapamiętanego tunelu WireGuard jest jawnie opisane jako `VPN lokalny`: aktywne połączenie ma pierwszeństwo, przy jednym dostępnym tunelu wybór odbywa się automatycznie, a nazwa konkretnej osoby nie jest zaszyta w aplikacji.
- Przełączenie systemowej blokady sleep: przed jednorazowym systemowym oknem hasła panel wyjaśnia, że hasło odbiera wyłącznie macOS, a nadawana zgoda pozwala tylko włączać i wyłączać blokadę uśpienia. Zgodę można później usunąć w menu zębatki.
- Opcjonalne uruchamianie przy logowaniu.
- Oszczędna praca w tle: przy zamkniętym panelu sekundowy pozostaje wyłącznie licznik transferu, a cięższe odczyty Wi-Fi, systemu i VPN są ograniczone do potrzeb widoku. Szlauch pilnuje jednej działającej instancji; okna developerskiego podglądu nigdy nie dopisują danych do historii.

## Build

```bash
./scripts/build-macos-app.sh
open -na "Szlauch.app"
```

Build tworzy aplikację universal dla Apple Silicon i Intel z minimalną wersją systemu macOS 13.

Test wyboru profilu WireGuard bez przełączania bieżącego tunelu:

```bash
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-vpn
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-sleep
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-rate-format
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-network
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-hotspot-history
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-personal-hotspot
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-wifi-selection
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-navigation
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-weather
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-runtime
"Szlauch.app/Contents/MacOS/Szlauch" --self-test-theme
```

## DMG

```bash
./scripts/build-dmg.sh
./scripts/test-release.sh
```

Skrypt generuje w `dist/` neutralny instalator drag-and-drop z aliasem `Applications`. Podpisana paczka przeznaczona do wysyłki wymaga certyfikatu Apple Developer oraz zapisanego profilu notaryzacji:

```bash
SZLAUCH_SIGN_IDENTITY="Developer ID Application: ..." \
SZLAUCH_NOTARY_PROFILE="SzlauchNotary" \
./scripts/build-dmg.sh
```

Bez `Developer ID Application` skrypt nadal tworzy sprawny DMG do lokalnych testów, ale macOS może zablokować aplikację pobraną przez inną osobę.

Po zaakceptowaniu zgłoszenia przez Apple skrypt automatycznie dołącza ticket
notaryzacji do DMG. Finalny plik można sprawdzić poleceniami:

```bash
xcrun stapler validate dist/Szlauch-*.dmg
spctl --assess --type open --context context:primary-signature --verbose=4 dist/Szlauch-*.dmg
```

## Prywatność i uprawnienia

Szlauch zapisuje historię transferu i ustawienia wyłącznie lokalnie. Do pobierania
prognozy wysyła lokalizację lub wybraną miejscowość do dostawcy pogody. Lokalizacja
jest również wymagana przez macOS do wyświetlania nazw pobliskich sieci Wi-Fi.
Szczegóły opisuje [PRIVACY.md](PRIVACY.md).

Historia hotspotu nalicza dane wyłącznie wtedy, gdy `Szlauch.app` działa. Nie obejmuje ruchu telefonu ani innych urządzeń podpiętych do hotspotu. `Hotspot` oznacza połączenie zgłaszane przez macOS jako kosztowne, na przykład tethering telefonu; dzienne sumy można wyzerować z widoku historii hotspotu. Dla ciągłego pomiaru warto włączyć opcję uruchamiania przy logowaniu.

Szybkie łączenie z telefonem zapisuje lokalnie tylko wskazaną nazwę sieci. Publiczne API macOS pozwala Szlauchowi przełączać się na dostępny albo już zapamiętany hotspot, ale nie udostępnia aplikacjom listy urządzeń `Instant Hotspot` pokazywanej przez systemowy panel Continuity. Jeżeli telefon nie nadaje sieci w danej chwili, trzeba najpierw włączyć `Hotspot osobisty` na telefonie.

Bilans ruchu w szczegółach transferu sumuje aktywne fizyczne łącza Maca, na przykład równoczesne Wi-Fi i USB LAN, ale nie dodaje osobno wirtualnego interfejsu VPN, aby nie liczyć tych samych danych dwukrotnie. VPN skonfigurowany na routerze przechodzi przez zwykłe Wi-Fi lub Ethernet, więc jest objęty pomiarem. Rozbicie pokazuje wartości `Wi-Fi`, `Hotspot` i innych łączy, a kolorowa kropka wskazuje kategorię aktualnie naliczaną.

Prognoza domyślnie pochodzi z automatycznego modelu Open-Meteo. W rozwinięciu można przełączyć dane na DWD ICON lub MET Norway bez rejestracji i klucza API. Jakość powietrza jest pobierana osobno z Open-Meteo Air Quality API i pokazuje europejski AQI oraz PM2.5. Systemowa aplikacja Pogoda jest szybkim dodatkowym widokiem lokalizacji, a nie źródłem odczytywanym bezpośrednio przez aplikację.

Sterowanie VPN wymaga zainstalowanego WireGuard i co najmniej jednego tunelu. Szlauch steruje usługą VPN WireGuard zarejestrowaną w macOS, a nie samym oknem aplikacji WireGuard. Na każdym Macu zapamiętuje osobno ostatnio aktywny tunel. Jeśli na komputerze jest kilka tuneli i żaden nie był wcześniej wybrany przez Szlauch, wystarczy raz połączyć właściwy tunel w WireGuard; aplikacja go zapamięta i od tej chwili pozwoli nim sterować z paska, także po zamknięciu aplikacji WireGuard.

Przy pierwszym użyciu `Nie usypiaj` Szlauch prosi macOS o jednorazową zgodę administratora. Tworzy ona ograniczoną regułę tylko dla dwóch poleceń przełączających systemową blokadę uśpienia; aplikacja nie otrzymuje i nie zapisuje hasła. Anulowanie systemowego okna nie jest błędem i nie pozostawia komunikatu w panelu. Zgodę można wycofać z menu zębatki przez `Usuń zgodę na blokowanie uśpienia`; macOS poprosi wtedy o autoryzację do usunięcia reguły.

## Typografia i testy

Nazwa i tytuły widoków używają Romie, a liczby i etykiety Roobert. Licencjonowane pliki OTF nie są dołączane do
publicznego repozytorium. Właściciel licencji może umieścić
`Romie-Regular.otf`, `Roobert-Regular.otf` i `Roobert-Bold.otf` w
`.local/brand-fonts/` albo wskazać katalog przez `SZLAUCH_FONT_DIR`.
Fonty rejestrują się tylko w procesie aplikacji, bez instalacji w systemie.
Build bez tych plików używa systemowych fontów macOS.

```bash
SZLAUCH_REQUIRE_BRAND_FONTS=1 ./scripts/build-macos-app.sh
zsh scripts/test-self.sh
./Szlauch.app/Contents/MacOS/Szlauch --self-test-panel --preview-window
./Szlauch.app/Contents/MacOS/Szlauch --snapshot .local/screens
./Szlauch.app/Contents/MacOS/Szlauch --snapshot .local/native --native-controls
```

Test `--self-test-panel` wysyła kliknięcia i przeciągnięcia do własnego okna z danymi testowymi poza ekranem. Uruchom go w sesji graficznej macOS. Samo `--preview-window` otwiera okno podglądu bez drugiego licznika w pasku menu. Podgląd zapamiętuje własny wygląd, ale nowe pomiary zachowuje tylko w pamięci. Zamknij go krzyżykiem albo skrótem Cmd+W.

Build wydawniczy jest optymalizowany (`-O`). Do szybkiej lokalnej kontroli
można ustawić `SZLAUCH_OPTIMIZATION=-Onone`.
Jeśli certyfikat i profil notaryzacji są w osobnym pęku kluczy, ustaw
`SZLAUCH_SIGN_KEYCHAIN`; pęk musi być odblokowany w macOS.

```bash
SZLAUCH_REQUIRE_BRAND_FONTS=1 SZLAUCH_REQUIRE_NOTARIZATION=1 ./scripts/test-release.sh
```

Reset hotspotu zeruje tylko prezentowane statystyki hotspotu, bez kasowania
historycznych sum transferu Maca. Jednostki sieciowe są dziesiętne:
1 MB/s = 1 000 000 B/s = 8 Mb/s. Pamięć procesów to suma RSS, a 100% w rankingu
CPU oznacza jeden rdzeń, nie cały procesor.
