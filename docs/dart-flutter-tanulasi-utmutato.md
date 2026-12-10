# Dart és Flutter – tanulási útmutató a gtracker3 projekthez

Ez az útmutató a projektben ténylegesen használt Dart nyelvi elemeket és Flutter
fogalmakat magyarázza el. A cél, hogy a kódban látott szintaxisról tudd, mi az,
mit csinál, és miért használjuk.

## 1. Dart és Flutter: két külön réteg

**A Dart** a programozási nyelv. Meghatározza többek között:

- hogyan deklarálunk változókat és típusokat;
- hogyan működnek a függvények, osztályok, kivételek és az aszinkron kód;
- hogyan kezeljük a listákat, mapeket és JSON-adatokat.

**A Flutter** Dartban írt felhasználói felületi keretrendszer. A widgetekből
építi fel a képernyőt, és eszközöket ad az állapot, elrendezés, navigáció és
felhasználói események kezeléséhez.

A projektben ezen felül csomagok végzik a külső feladatokat: például a
`mqtt_client` az MQTT-kommunikációt, a `geolocator` a telefon helymeghatározását,
a `flutter_map` pedig a térképet biztosítja.

## 2. Dart-forrásfájlok, importok és exportok

Egy Dart-fájl önálló forrásfájl. Az `import` teszi elérhetővé más fájlok vagy
csomagok deklarációit:

```dart
import 'package:flutter_map/flutter_map.dart';
import 'package:gtracker3/models/tracker_status.dart';
```

- A `package:...` import egy csomag által biztosított könyvtárat vagy a projekt
  `lib/` könyvtárán belüli fájlt jelöl.
- A `dart:async`, `dart:convert` és `dart:math` beépített Dart-könyvtárak.
- A relatív import (`../models/...`) az aktuális fájl helyéhez viszonyít.

Az `export` továbbadja egy másik fájl publikus típusait. A projekt
`lib/settings.dart` fájlja például exportálja az új konfigurációs fájlt, így a
régi importútvonalat használó kód sem törik el azonnal. Hasonló okból a
`tracker_mqtt.dart` a modellek egy részét is exportálja.

A Dartban az aláhúzással kezdődő nevek – például `_TrackerPageState` vagy
`_sendRequest` – a saját **library-jükön belül** privátak. Ez nem osztályszintű
privát hozzáférés: ugyanazon Dart-fájl többi kódja hozzáférhet hozzájuk, másik
library viszont nem.

## 3. Típusok és generikus típusok

A változóknak, mezőknek és függvényeknek típusa van:

```dart
String trackerPrefix = 'gtracker/01';
int batteryPercent = 80;
bool isConnected = false;
```

A fordító sok esetben kikövetkezteti a típust, ezért a típus ismételt kiírása
helyett használható a `var`:

```dart
var permission = await Geolocator.checkPermission();
```

A `var` nem jelent dinamikus típusosságot: a fordító a kezdőérték alapján
kikövetkezteti a típust, és utána ellenőrzi a használatot.

A **generikus típusok** egy másik típusra paraméterezett típusok:

- `List<TrackerPosition>`: trackerpozíciók listája;
- `Map<String, dynamic>`: szöveges kulcsú map, amelynek értéke többféle lehet;
- `Future<TrackerStatus>`: később megérkező trackerstátusz;
- `Stream<TrackerConnectionState>`: időben érkező kapcsolati állapotok.

Ez segíti a fordítót abban, hogy a kód helyes értéktípusokkal dolgozzon.

### `dynamic` és JSON

A JSON objektum mezőinek típusa futás közben derül ki, ezért a dekódolt
`Map<String, dynamic>` értéke `dynamic`. A `dynamic` gyakorlatilag kikapcsolja
az adott érték statikus típusellenőrzését. Emiatt a projekt a JSON feldolgozás
határán ellenőrzi a bejövő értékeket, majd típusos modellt épít belőlük.

Például a `TrackerPosition.fromJson()` ellenőrzi, hogy a `lat` és `lon`
szám-e, véges érték-e, és a földrajzi tartományba esik-e. Ezután
`TrackerPosition` példányt ad vissza.

## 4. Null safety és opcionális adatok

Dartban egy típus alapértelmezés szerint nem fogadhat `null` értéket:

```dart
String name = 'tracker';
String? optionalName;
```

A `?` azt jelenti, hogy az érték hiányozhat. A tracker státuszának GPS-fix
mezője például `bool?`, mert a firmware egyes válaszaiban nincs ilyen mérés.

Gyakori nullkezelő operátorok:

- `value?`: null esetén ne hívd meg az utána álló műveletet, például
  `_client?.disconnect()`;
- `value ?? fallback`: használj alapértéket, ha `value` null;
- `value ??= expression`: csak akkor adj értéket, ha a bal oldal null;
- `value!`: a programozó kijelenti, hogy az érték biztosan nem null. Ha mégis
  null, futásidejű hiba keletkezik.

A `!` ezért nem általános nullkezelés; csak akkor használható biztonságosan, ha
az érték nem-null volta korábban már garantált.

A `TrackerStatus` mérési mezői azért opcionálisak, mert a tracker válasza
hiányos lehet. A UI ezt például `—` karakterrel vagy „No data” szöveggel
jeleníti meg, nem talál ki helyettük mért értéket.

## 5. Változók: `final`, `const`, `late` és `static`

- `final`: egyszer kaphat értéket, de az értéket futás közben is ki lehet
  számítani. A `final status = await ...` erre példa.
- `const`: fordítási időben ismert, megváltoztathatatlan érték. A konfiguráció
  konstansai és a widgetekben használt konstans értékek ilyenek.
- `late`: a mező inicializálása későbbre tolódik. A `late final` mezőt később,
  de csak egyszer kell beállítani. A `TrackerPage` ilyen módon hozza létre az
  MQTT-szolgáltatást az `initState()` során.
- `static`: az osztályhoz tartozik, nem egy példányhoz. Az `AppSettings`
  konstansai `static const` értékek.

Az `abstract final class AppSettings` olyan osztályt jelöl, amelyből nem
hozható létre példány, és konfigurációs névtérként szolgál; a beállítások az
osztály nevén keresztül érhetők el.

## 6. Függvények, paraméterek és callbackek

A függvény bemeneteket fogad és értéket adhat vissza:

```dart
Future<String?> connectTracker(String trackerPrefix) async { ... }
```

A visszatérési típus itt `Future<String?>`: a művelet aszinkron, az eredménye
később érkezik meg, és az eredmény lehet szöveges hiba vagy `null` siker esetén.

### Névvel ellátott paraméterek

A kapcsos zárójelben szereplő konstruktor- és függvényparaméterek névvel
adhatók meg:

```dart
TrackerPosition(latitude: 47.5, longitude: 19.0)
```

A `required` kötelezővé teszi a megnevezett paramétert. Ez olvashatóbbá és
nehezebben elronthatóvá teszi a sok paraméteres widget- és modellhívásokat.

### Callback és closure

A **callback** olyan függvény, amelyet egy másik komponens később meghív.
Például a gomb `onPressed` paramétere callback:

```dart
onPressed: isConnected ? requestTrackerStatus : null
```

A feltétel miatt a callback csak kapcsolat esetén aktív. Flutterben a
`onPressed: null` általában letiltott gombot jelent.

A **closure** névtelen függvény, amely a környezetében lévő változókat is
használhatja:

```dart
onPressed: () async {
  await confirmTurnOffTracker();
}
```

A `() => expression` rövid függvényalak. Például a `turnOnGPS()` egy másik
metódust hív meg előre megadott paraméterekkel.

### Metódusreferencia (tear-off)

Egy meglévő metódus átadható függvényként, meghívás nélkül:

```dart
run: _mqttService.runSensorTest
```

Ez nem futtatja le azonnal a tesztet; a hivatkozást adja át, amelyet a közös
diagnosztikai metódus később meghív.

## 7. Osztályok, konstruktorok és objektumorientált alapok

A Dart osztály mezőkből és metódusokból áll. A projekt például külön osztályt
használ a tracker állapotához, a térképhez és az MQTT-szolgáltatáshoz.

### Konstruktorok

A konstruktor hoz létre egy példányt. A rövidített `this.field` forma a
paraméterből közvetlenül inicializál egy mezőt:

```dart
const TrackerPosition({required this.latitude, required this.longitude});
```

A `const` konstruktor akkor teszi lehetővé a fordítási idejű példányosítást, ha
az objektum összes releváns értéke konstans.

A Flutter widgetek konstruktorában gyakori a `super.key`: ez továbbadja a Flutter
által használt widgetkulcsot az ősosztálynak.

### Öröklés és felülírás

A `extends` öröklést jelöl. A `TrackerPage extends StatefulWidget` azt jelenti,
hogy a `TrackerPage` a Flutter állapottal rendelkező widgettípusára épül.

A `@override` annotáció azt jelzi, hogy a metódus egy ősosztály vagy interfész
metódusát valósítja meg vagy írja felül. Ilyen például a widget `build()` és a
state `initState()` metódusa.

### Getterek és `toString()`

A getter metódusszerű, de mezőként olvasható értéket számol:

```dart
bool get isPaired => _state == TrackerConnectionState.paired;
```

A `toString()` felülírása olvashatóbb napló- vagy hibaüzenetet ad egy objektum
szöveggé alakításakor.

### Enum

Az `enum` véges, névvel ellátott lehetőségeket definiál. A
`TrackerConnectionState` megakadályozza, hogy a kapcsolat állapotát tetszőleges
szöveggel kelljen reprezentálni. A `DiagnosticTest` ugyanezt teszi a
szenzor-, Flash- és ADC-tesztek neveivel.

## 8. Feltételek, switch, interpoláció és kollekciók

### Feltételes operátor

A `feltétel ? értékA : értékB` rövid feltételes kifejezés:

```dart
value: isConnected ? 'Available' : 'Not connected'
```

Hosszabb ágakhoz hagyományos `if`/`else` blokk használható.

### `switch` kifejezés

A projekt `switch` kifejezése egy értéket választ ki:

```dart
icon: switch (isGpsEnabled) {
  true => Icons.gps_fixed_rounded,
  false => Icons.gps_off_rounded,
  null => Icons.gps_not_fixed_rounded,
}
```

Itt mindhárom lehetséges érték – igaz, hamis, hiányzó – kap egy ikont.

### String interpoláció

A `$name` vagy `${expression}` egy értéket illeszt be a szövegbe:

```dart
'$signalStrengthDbm dBm'
'Could not ${shouldStart ? 'start' : 'stop'} recording'
```

### Listák, mapek és kollekciós vezérlők

- `[]` listát, `{}` mapet vagy halmazt jelöl a használt típustól függően.
- `for (final item in items)` végigiterál egy kollekción.
- A Flutter kollekcióban a `if (condition) Widget()` feltételesen ad hozzá
  elemet.
- A `...otherMap` spread operátor egy másik map tartalmát beemeli, például egy
  MQTT-parancs mezőinek összeállításakor.
- A `map()` átalakítja egy lista minden elemét; a `.toList()` az eredményt
  listává alakítja.
- A `List.unmodifiable()` nem módosítható nézetet/eredményt ad vissza.

### Kaszkádoperátor

A `..` operátor ugyanazon objektumon több műveletet végez egymás után:

```dart
final payload = MqttClientPayloadBuilder()
  ..addUTF8String(jsonEncode(command));
```

A bal oldali builder példány jön létre, azon lefut az `addUTF8String()`, a
kaszkád pedig magát a buildert hagyja a kifejezés eredményeként.

## 9. Aszinkron programozás: `Future`, `async` és `await`

Hálózati kérés, adattárolás vagy helylekérés nem feltétlenül fejeződik be
azonnal. A Dart ezt **aszinkron programozással** kezeli, hogy közben a felület
ne fagyjon le.

- A `Future<T>` egy később megérkező `T` értéket vagy hibát jelöl.
- Az `async` egy függvényt aszinkronná tesz; az ilyen függvény `Future`-t ad
  vissza.
- Az `await` megvár egy `Future` eredményét az adott aszinkron függvényen belül.

Példa a projektből:

```dart
final status = await _mqttService.requestStatus();
```

A futás itt megvárja a broker válaszát, de a Flutter eseményciklusa közben más
feladatokat is kezelhet. Ha az eredmény megérkezik, a képernyő ellenőrzi, hogy
még létezik-e, majd frissíti az állapotot.

### `unawaited()`

Néha egy aszinkron műveletet el kell indítani, de az aktuális kódnak nem kell
megvárnia. Az `unawaited(future)` ezt szándékosan és láthatóan jelzi. A projekt
ilyet használ például egy frissítő kérés vagy erőforrás-lezárás elindításánál.
Ez nem nyeli el automatikusan a hibákat; csak azt jelöli, hogy a hívó nem várja
meg az eredményt.

### Stream, subscription, completer és timer

Az MQTT-kapcsolat állapota időben többször változhat, ezért nem egyetlen
`Future`, hanem `Stream<TrackerConnectionState>` közvetíti az eseményeket.

- A `Stream` események sorozata.
- A `listen()` feliratkozik az eseményekre, és `StreamSubscription`-t ad
  vissza.
- A `cancel()` megszünteti a feliratkozást; ezt a widget `dispose()` során meg
  kell tenni.
- A `StreamController.broadcast()` több figyelőnek is továbbít állapotokat.
- A `Completer<T>` lehetővé teszi, hogy a program egyik része később teljesítsen
  egy `Future`-t. Az MQTT-réteg a kérésazonosítóhoz tartozó completert fejezi be,
  amikor megérkezik a válasz.
- A `Timer` késleltetett vagy időzített műveletet futtat. A session lease
  megújítása és lejárata ilyen időzítőkkel történik.

## 10. Hibakezelés

A Dart kivételeket dobhat és kezelhet:

```dart
try {
  await _mqttService.connect(host);
} on Exception catch (error) {
  // Show the error to the user.
} finally {
  // Clear the pending indicator whether the request succeeded or failed.
}
```

- A `try` tartalmazza a hibát okozható műveletet.
- Az `on SomeType` egy adott kivételtípusra szűkít.
- A `catch` eléri a kivétel objektumát.
- A `finally` siker és hiba után is lefut; ezért jó hely a „folyamatban” jelzés
  megszüntetésére.
- A `throw` kivételt jelez.
- A `rethrow` a kezelt kivételt az eredeti hibával és stack trace-szel együtt
  továbbdobja.

A projekt `FormatException`-t használ hibás firmware-adat esetén,
`ArgumentError`-t hibás bemenetre, és `TrackerMqttException`-t a tracker- vagy
kapcsolati hibakódokhoz. A felület a hibák egy részét SnackBarban mutatja meg.

## 11. Flutter widgetek és a deklaratív felület

Flutterben a felület **widgetek fája**. A `build()` metódus azt írja le, hogy az
aktuális adatokból milyen widgetfa jelenjen meg. Általában nem kézzel
módosítjuk a képernyő pixeleit: új állapotot adunk meg, majd a Flutter újra
felépíti az érintett widgeteket.

### `StatelessWidget`

Olyan widget, amely maga nem tárol változó állapotot. Bemeneteket kap, majd a
`build()` metódusban megjeleníti őket. A projekt különálló státusz-, térkép- és
gombwidgetjei ilyenek.

### `StatefulWidget` és `State`

Olyan widget, amelynek adatai idővel változnak. A `TrackerPage` maga a
`StatefulWidget`, változó mezőit pedig a hozzá tartozó `_TrackerPageState`
tárolja.

- `initState()` egyszer fut le a state létrehozásakor. Itt jön létre az
  MQTT-szolgáltatás és az állapotfigyelő.
- `setState(() { ... })` jelzi Flutternek, hogy a state módosult, ezért a
  képernyőrész újraépítése szükséges. A `setState` nem adatbázis és nem menti
  tartósan az adatokat.
- `dispose()` a widget végleges eltávolításakor fut le. Itt kell lemondani a
  stream-feliratkozásokat és bezárni a vezérlőket/szolgáltatásokat.
- `mounted` azt jelzi, hogy a `State` még része-e a widgetfának. Aszinkron
  művelet után ellenőrizni kell, mielőtt `setState`, Navigator vagy más UI
  művelet történne.

Ez fontos, mert egy hálózati kérés közben a felhasználó elhagyhatja a képernyőt.
Ilyenkor a válasz még megérkezhet, de a régi state már nem frissíthető.

### `BuildContext`

A `BuildContext` egy widget helyét képviseli a widgetfában. Ezen keresztül
érhetők el a környező szolgáltatások:

- `Theme.of(context)`: az aktuális téma;
- `MediaQuery`: képernyőméret és szövegméretezés;
- `Navigator.of(context)`: navigáció és dialógus bezárása;
- `ScaffoldMessenger.of(context)`: SnackBar megjelenítése.

Aszinkron `await` után a kontextust csak akkor szabad használni, ha az érintett
widget még él. Erre szolgál a `mounted` vagy a lokális kontextus
`sheetContext.mounted` ellenőrzése.

## 12. Flutter-elrendezés és interakciók

A fontosabb használt elrendező widgetek:

- `Row` és `Column`: vízszintes és függőleges elrendezés;
- `Expanded`: a szülő `Row`/`Column` megmaradó helyét veszi fel;
- `Stack` és `Positioned`: widgeteket egymásra, illetve pontos helyre tesz;
- `Padding`, `SizedBox`, `Container`: térköz, méret és dekoráció;
- `SafeArea`: elkerüli a rendszerfelületek – például a kamera kivágása – alatti
  területeket;
- `LayoutBuilder`: az elérhető méret alapján választ elrendezést;
- `Wrap`: a tartalmat új sorba töri, ha nincs elég szélesség;
- `SingleChildScrollView`: görgethetővé tesz egy tartalmat.

A projekt státuszsávja és vezérlősávja a `LayoutBuilder` és `MediaQuery`
segítségével reagál a képernyőméretre, illetve a nagyobb szövegméretre.

A `MaterialApp`, `Scaffold`, `AppBar`, `FilledButton`, `IconButton` és
`SnackBar` a Material megjelenéshez és alapvető alkalmazásszerkezethez
kapcsolódik. A projekt widgetjei a `material_ui` csomagból importálják ezeket
az UI-elemeket.

Gyakori UI-minták:

- `onPressed: null`: a gomb letiltása;
- `CircularProgressIndicator`: folyamatban lévő kérés jelzése;
- `showDialog()`: megerősítő vagy eredményablak;
- `showModalBottomSheet()`: alulról felnyíló kapcsolatkezelő panel;
- `Navigator.pop()`: az aktuális dialógus vagy panel bezárása;
- `ScaffoldMessenger` + `SnackBar`: rövid visszajelzés vagy hibaüzenet.

## 13. A projekt fő adatfolyama

1. A `main()` betölti a telepítés egyedi azonosítóját a
   `SharedPreferencesAsync` tárolóból.
2. A `MyApp` létrehozza az alkalmazás témáját, és megjeleníti a `TrackerPage`
   oldalt.
3. A `TrackerPage` létrehozza a `TrackerMqttService` példányt, majd figyeli a
   kapcsolati állapot streamjét.
4. A felhasználói művelet – például státuszlekérés – meghívja a szolgáltatást
   egy callbacken keresztül.
5. A szolgáltatás MQTT-parancsot küld, megvárja a megfelelő azonosítójú választ,
   majd JSON-ból típusos modellt épít.
6. A képernyő `setState()`-tel frissíti a megjelenített adatokat.
7. Az új állapotot a kisebb, lehetőleg állapotmentes widgetek kapják meg
   paraméterként.

## 14. JSON és firmware-válasz feldolgozása

A `jsonDecode()` általános Dart-értékeket ad vissza, nem automatikusan
projektmodellt. Emiatt a feldolgozás tipikus lépései:

1. Ellenőrizni, hogy a válasz megfelelő alakú-e (`Map<String, dynamic>`).
2. Megvizsgálni a szükséges mezők típusát (`is`, `is!`).
3. Ellenőrizni a tartományokat és az üzleti szabályokat.
4. `TrackerStatus` vagy `TrackerPosition` példányt létrehozni.
5. Hibás válasznál kivételt dobni ahelyett, hogy hamis alapértéket használnánk.

Például a pozíció koordinátáit nem elég `double`-ként kezelni: a szélességnek
-90 és 90, a hosszúságnak -180 és 180 fok közé kell esnie.

## 15. Widgettesztek és unit tesztek

A projekt `flutter_test`-et használ.

- A `test()` egy logikai vagy modellviselkedést ellenőrző teszt.
- A `testWidgets()` widgetfát épít fel egy tesztkörnyezetben, és felhasználói
  műveleteket is szimulálhat.
- A `WidgetTester.pumpWidget()` megjeleníti a tesztelendő widgetet.
- A `find.text()`, `find.byType()` és hasonló keresők widgeteket találnak.
- Az `expect(actual, matcher)` ellenőrzi az elvárt eredményt.
- A `pumpAndSettle()` megvárja, hogy az animációk és UI-frissítések
  befejeződjenek.

A `tracker_status_test.dart` a GPS-jelerősség számítását ellenőrzi.
A `widget_test.dart` azt vizsgálja, hogy kapcsolat nélkül le vannak-e tiltva a
tracker műveletei, mozgatható-e a térkép, és elutasítódik-e az érvénytelen
tracker prefix.

## 16. Mit nem használ még a projekt?

A képernyő állapotát jelenleg a `TrackerPage` saját `State` osztálya kezeli.
Nincs még külön `ChangeNotifier`, Provider, Riverpod, Bloc vagy más központi
állapotkezelő. Ezek nem Dart nyelvi elemek, hanem külön Flutter-ökoszisztéma
megoldások; csak akkor érdemes bevezetni őket, ha az állapot vagy az alkalmazás
növekedése indokolja.

## 17. Rövid fogalomtár

| Fogalom | Rövid jelentés |
| --- | --- |
| Widget | A Flutter felületének egy deklaratív építőeleme |
| Widget tree | A képernyőt alkotó, egymásba ágyazott widgetek fája |
| `State` | Egy `StatefulWidget` változó, újraépíthető állapota |
| `BuildContext` | Egy widget helye és hozzáférése a környező Flutter-környezethez |
| `Future<T>` | Egy később elkészülő `T` eredmény |
| `Stream<T>` | Időben egymás után érkező `T` események sorozata |
| Callback | Később meghívandó függvény átadása |
| Null safety | A fordító által ellenőrzött szabályrendszer a `null` kezelésére |
| Generikus típus | Típussal paraméterezett típus, például `List<String>` |
| Factory constructor | Olyan konstruktor, amely példány létrehozását vagy átalakítását szabályozza |
| `setState()` | Jelzi a Flutternek, hogy az adott state újraépítése szükséges |
| `dispose()` | A widgethez kötött erőforrások felszabadításának életciklus-pontja |
