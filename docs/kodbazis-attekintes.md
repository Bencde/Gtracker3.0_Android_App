# A kódbázis felépítése

Ez a dokumentum a `lib/` könyvtár jelenlegi felosztását, az egyes fájlok
felelősségi körét és az alkalmazás fő működési folyamatát mutatja be.

## Könyvtárstruktúra

```text
lib/
  main.dart
  app.dart
  settings.dart
  config/
    app_settings.dart
  features/
    tracker/
      tracker_page.dart
      widgets/
        connection_menu.dart
        saved_routes_sheet.dart
        tool_rail.dart
        tracker_controls.dart
        tracker_map_view.dart
        tracker_status_bar.dart
  models/
    diagnostic_test.dart
    saved_route.dart
    tracker_connection_state.dart
    tracker_mqtt_exception.dart
    tracker_position.dart
    tracker_status.dart
  services/
    app_identity.dart
    location_service.dart
    saved_route_repository.dart
    tracker_mqtt.dart
```

## Alkalmazásindítás és konfiguráció

### `lib/main.dart`

Az alkalmazás belépési pontja:

1. Inicializálja a Flutter keretrendszert.
2. Betölti vagy létrehozza az adott telepítés egyedi azonosítóját a
   `loadInstallationId()` függvénnyel.
3. Elindítja a `MyApp` gyökér widgetet.

Az `app.dart` exportja miatt a régebbi, `main.dart`-ot importáló tesztek továbbra
is elérik a `MyApp` osztályt.

### `lib/app.dart`

A `MyApp` állítja össze az alkalmazás gyökér widgetfáját:

- létrehozza a Material 3 témát és a színbeállításokat;
- beállítja az alkalmazás címét és az AppBar, illetve a kitöltött gombok
  megjelenését;
- a `TrackerPage` képernyőt helyezi el kezdőoldalként.

### `lib/config/app_settings.dart`

Az `AppSettings` az alkalmazás futásához használt konfigurációs értékeket
tartalmazza. Az MQTT broker címe és hitelesítő adatai, valamint a tracker
prefixe és párosítókulcsa fordítási környezeti változókból érkezik. A helyi
értékek a Git által figyelmen kívül hagyott
`lib/config/app_settings.local.json` fájlból adhatók meg.

**Biztonsági megjegyzés:** a `--dart-define-from-file` értékei is bekerülnek a
kliensalkalmazásba, ezért a lefordított alkalmazásból kinyerhetők. Ez a
megoldás a forráskódból és a verziókezelésből tartja távol az értékeket, de
nem teszi őket titkossá. Éles környezetben rövid élettartamú hitelesítő adatot
vagy szerveroldali hitelesítést kell használni.

### `lib/settings.dart`

Kompatibilitási átjáró: az új `config/app_settings.dart` fájlt exportálja. Új
kódban közvetlenül a `config/app_settings.dart` importja ajánlott.

## Tracker funkció

### `lib/features/tracker/tracker_page.dart`

A `TrackerPage` a tracker fő képernyője. Jelenleg ez a képernyő kezeli az
alkalmazás trackerhez kapcsolódó állapotát és műveleteit.

Az állapot többek között a következőket foglalja magában:

- broker- és trackerkapcsolat, valamint csatlakozás közbeni állapot;
- felvétel, GPS és az egyes műveletek folyamatban lévő állapota;
- tracker státuszadatai, például jelerősség és akkumulátortöltöttség;
- a tracker és a telefon pozíciója, illetve a rögzített útvonal;
- az éppen futó diagnosztikai teszt.

Fő műveletek:

- tracker csatlakoztatása, párosítása és leválasztása;
- státuszadatok lekérése;
- szenzor-, Flash- és ADC-diagnosztika futtatása, eredményük megjelenítése;
- a tracker GPS-ének be- és kikapcsolása;
- tracker kikapcsolásának megerősítése;
- egyszeri pozíció és rögzített útvonal lekérése, valamint a térkép mozgatása;
- a telefon aktuális helyének lekérése a `AppLocationService` segítségével;
- folyamatos rögzítés indítása és leállítása;
- letöltött útvonal rögzítéshez rendelése, helyi mentése és listázása;
- több mentett útvonal egyidejű térképi megjelenítése, láthatóságuk
  kapcsolása és megerősített törlése;
- a kapcsolatkezelő panel megnyitása;
- MQTT-előfizetés, szolgáltatás és szövegvezérlő felszabadítása a widget
  megszűnésekor.

A képernyő a megjelenítéshez külön widgeteket használ, de az üzleti műveletek és
az állapotkezelés még a `_TrackerPageState` osztályban vannak. Külön
`TrackerController` jelenleg nincs; ez lehet egy későbbi refaktorálási lépés.

## Megjelenítő widgetek

### `lib/features/tracker/widgets/tracker_status_bar.dart`

- A tracker elérhetőségét, a mobilhálózati jelet, a GPS-állapotot és az
  akkumulátort jeleníti meg.
- A `StatusCell` egy-egy adatcsempét rajzol ki.
- A rendelkezésre álló hely és a szövegméret alapján két- vagy
  négyoszlopos elrendezést választ.

### `lib/features/tracker/widgets/tracker_controls.dart`

Az oldal alsó vezérlősávja:

- egyszeri pozíció lekérése;
- folyamatos rögzítés indítása vagy leállítása;
- a művelet közbeni betöltésjelzés;
- keskeny képernyőn vagy nagy szövegméretnél függőleges gombelrendezés.

### `lib/features/tracker/widgets/connection_menu.dart`

A tracker csatlakoztatására és leválasztására szolgáló panel:

- megjeleníti a broker- és trackerkapcsolat állapotát;
- tracker prefixet kér be;
- megjeleníti a csatlakozási hibát;
- csatlakozási és leválasztási műveletet indít.

### `lib/features/tracker/widgets/tool_rail.dart`

Görgethető, függőleges eszköztár-konténer. A konkrét gombokat a képernyő adja
át neki, így a widget azok üzleti működését nem kezeli.

### `lib/features/tracker/widgets/tracker_map_view.dart`

A térkép nézet:

- OpenStreetMap csempéket jelenít meg;
- megmutatja a tracker és a telefon helyét;
- minden látható, mentett útvonalat külön, az útvonalhoz rendelt színű
  vonallal rajzol ki;
- fogad külső `MapController` példányt, amin keresztül a képernyő
  középpontba állíthatja vagy az összes kijelölt útvonalhoz illesztheti a
  térképet.

A fájl `MapAttribution` widgetje a térképattribúció szövegét jeleníti meg.

### `lib/features/tracker/widgets/saved_routes_sheet.dart`

A mentett útvonalak listáját jeleníti meg. Az egyes útvonalak láthatósága
függetlenül kapcsolható; törlés előtt megerősítést kér.

## Adatmodellek

### `lib/models/diagnostic_test.dart`

A támogatott diagnosztikai teszteket írja le: `sensor`, `flash` és `adc`.

### `lib/models/tracker_connection_state.dart`

A tracker MQTT-kapcsolatának állapotait írja le: lekapcsolt, csatlakozó,
brokerhez csatlakozott, párosító, párosított és párosítást bontó állapot.

### `lib/models/tracker_status.dart`

A tracker státuszválaszának típusos modellje. Tárolja a GPS, a felvétel, a
jelerősség, az akkumulátor és a GPS-mérések értékeit. A `fromJson()` JSON-adatból
hozza létre, a `gpsStrengthPercent` pedig becsült, 0–100 közötti GPS-jelminőséget
számol a rendelkezésre álló adatokból.

### `lib/models/tracker_position.dart`

Egy földrajzi koordinátát reprezentál. A `fromJson()` ellenőrzi a
szélesség/hosszúság adattípusát és érvényes tartományát; hibás koordináta esetén
`FormatException` kivételt dob.

### `lib/models/saved_route.dart`

A készüléken tárolt útvonal modellje. Tartalmazza a helyben kiosztott
rögzítéssorszámot és azonosítót, a tracker prefixet, a koordinátákat, a
létrehozási és módosítási időt, a vonal színét, a térképi láthatóságot és a
rögzítés állapotát. JSON-konverzió közben ellenőrzi a mentett adatokat.

### `lib/models/tracker_mqtt_exception.dart`

Az MQTT-műveletekhez tartozó kivételtípus. A művelet nevét és a hibakódot tárolja.

## Szolgáltatások

### `lib/services/tracker_mqtt.dart`

A trackerrel folytatott MQTT-kommunikációt kezeli:

- TLS-kapcsolódás és leválasztás a brokerhez;
- tracker párosítása és a párosítás megszüntetése;
- parancsok küldése és válaszok kezelése;
- státusz, pozíció, útvonal és diagnosztikai eredmények lekérése;
- GPS, tracker tápellátás és folyamatos rögzítés vezérlése;
- válaszidőtúllépés, kapcsolatállapot, session lease és session-megújítás
  kezelése;
- szolgáltatáserőforrások felszabadítása.

A fájl a kapcsolódó modelleket és állapottípust is exportálja, így a meglévő
`tracker_mqtt.dart` importokat nem kellett azonnal minden hívási helyen
megváltoztatni.

### `lib/services/location_service.dart`

Az `AppLocationService` a telefon helyének lekérését végzi a Geolocator
csomaggal:

- ellenőrzi, hogy a helyszolgáltatás be van-e kapcsolva;
- ellenőrzi, illetve szükség esetén kéri a helyhozzáférési engedélyt;
- legfeljebb 15 másodperces, magas pontosságú helylekérést indít;
- a koordinátát `LatLng` értékként adja vissza.

A `LocationRequestException` a felhasználó számára megjeleníthető
helymeghatározási hibát hordoz.

### `lib/services/app_identity.dart`

Az alkalmazás egyedi telepítési azonosítóját olvassa be vagy hozza létre:

- a `SharedPreferencesAsync` tárolót használja;
- első indításkor véletlen, 22 karakteres alfanumerikus azonosítót generál;
- az azonosítót menti, majd az alkalmazás futása során gyorsítótárazza.

### `lib/services/saved_route_repository.dart`

A mentett útvonalakat, a trackerenként növekvő sorszámot és az aktuális
rögzítés helyi azonosítóját kezeli SQLite-adatbázisban. Egy sikeres rögzítés
indításakor új bejegyzést hoz létre; az ismételt, nem üres útvonalletöltések
ugyanazt a bejegyzést frissítik, üres válasz pedig nem törli a korábban mentett
pontokat. A rögzítés leállítása után a rekord lezárul, de az azonosító az
újrapróbálható letöltéshez megmarad. A láthatóság és a szín is tartós adat.

Az alkalmazás ad helyi rögzítésazonosítót, a firmware válasza viszont nem
tartalmaz ilyen azonosítót. Emiatt az útvonal és a rögzítés összerendelése
feltételezi, hogy a firmware az aktuális vagy legutóbb befejezett rögzítés
útvonalát adja vissza.

## Tesztek

- `test/tracker_status_test.dart`: a GPS-jelerősség becslésének fő eseteit
  ellenőrzi, például a mérések átlagolását, a fix nélküli korlátozást és a hiányzó
  adatot.
- `test/widget_test.dart`: a kapcsolat nélküli gombállapotokat, a térkép
  mozgathatóságát és az érvénytelen tracker prefix visszajelzését ellenőrzi.
- `test/saved_route_test.dart`: az útvonalmodell JSON-mentését, visszaállítását
  és hibás koordináták elutasítását ellenőrzi.
- `test/saved_route_repository_test.dart`: a sorszámozást, ismételt és üres
  letöltéseket, törlést, befejezést, valamint az adatbázis újranyitásakor
  megmaradó adatokat ellenőrzi.
- `test/saved_routes_sheet_test.dart`: a láthatóságkapcsolót, az üres listát és
  a törlés megerősítését vagy megszakítását ellenőrzi.
- `test/tracker_map_view_test.dart`: a látható útvonalak színét és a rejtett
  útvonalak kihagyását ellenőrzi.

## Fő működési adatfolyam

```text
main.dart
  ├─ app_identity.dart: telepítési azonosító betöltése
  └─ app.dart: MyApp és téma
       └─ TrackerPage
            ├─ tracker_mqtt.dart: tracker kommunikáció
            ├─ location_service.dart: telefon helye
            ├─ saved_route_repository.dart: helyi útvonaltárolás
            ├─ models/: típusos adatok és állapotok
            └─ widgets/: képernyő részei
```

## Új módosítások elhelyezése

- Új, trackerhez kapcsolódó képernyőelem: `features/tracker/widgets/`.
- Új, JSON-adatot vagy állapotot leíró típus: `models/`.
- Külső API-val vagy eszközfunkcióval kommunikáló kód: `services/`.
- Alkalmazásszintű konstans: `config/app_settings.dart`.
- A tracker képernyő összeállítása és jelenlegi műveletkezelése:
  `features/tracker/tracker_page.dart`.
