# Queue FAB Patches

Morphe-Patch für **AntennaPod 3.13.0** (`de.danoeh.antennapod`). Er fügt in der Playlist-Ansicht (Queue) unten rechts einen Floating Action Button mit der Content-Beschreibung **„An Ende der Playlist springen“** hinzu.

- Tipp bei mindestens einem Eintrag: `smoothScrollToPosition(itemCount - 1)` scrollt zum letzten Eintrag.
- Leere Playlist oder fehlender Adapter: keine Aktion.
- Während des Mehrfachauswahl-Menüs wird der Button ausgeblendet, damit bestehende Bedienelemente nicht überdeckt werden.
- Außer den unten dokumentierten Ergänzungen werden keine Funktionen geändert.

## Geänderte Stellen in der APK

1. `res/layout/queue_fragment.xml`: neuer `FloatingActionButton` mit `@+id/queue_scroll_to_end_fab`, vorhandenem Icon `@drawable/ic_arrow_full_down` und Theme-Farben `?attr/colorPrimary` / `?attr/colorOnPrimary`.
2. `res/values/strings.xml` und `res/values-de/strings.xml`: neuer String `queue_scroll_to_end_description` mit dem deutschen Text.
3. `QueueFragment.onCreateView`: genau ein zusätzlicher `invoke-static`-Aufruf vor `return-object`; er übergibt die Root-View an die Extension.
4. Neu gemergte Extension-Klassen unter `app/queuefab/extension/`.

## Voraussetzungen

- JDK 21 oder neuer
- Android SDK mit `platforms;android-36` und `build-tools;36.0.0`
- Morphe Desktop CLI: [morphe-desktop-*-all.jar](https://github.com/MorpheApp/morphe-desktop/releases)
- apktool für die Verifikation: [apktool.jar](https://github.com/iBotPeaches/Apktool/releases)
- Original-APK von AntennaPod 3.13.0

SDK-Pakete installieren:

```bash
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0"
```

Danach `sdk.dir` in `local.properties` setzen oder `ANDROID_HOME` verwenden. Das Morphe-Plugin verwendet standardmäßig `compileSdk 37`; das Extension-Modul überschreibt dies bewusst mit `compileSdk = 36`, weil API 37 nur als Preview verfügbar ist und für diesen Patch nicht benötigt wird.

## Build

```bash
cd queue-fab-patches
./gradlew buildAndroid
```

Ergebnis: `patches/build/libs/patches-1.0.0.mpp`.

## Patchen

```bash
java -jar morphe-desktop-2.8.0-all.jar patch \
  -p patches/build/libs/patches-1.0.0.mpp \
  -o AntennaPod-3.13.0-patched.apk \
  --validate \
  AntennaPod-3.13.0-original.apk
```

Der Patch heißt **„Scroll to queue end button“** und ist standardmäßig aktiviert. `--validate` verlangt unter anderem eine eindeutige Fingerprint-Übereinstimmung.

Morphe signiert das Ergebnis mit einem eigenen Schlüssel. Die Original-App muss daher vor der Installation deinstalliert werden; vorher ein Backup der AntennaPod-Daten erstellen.

## Verifikation

```bash
./verify-patched-apk.sh AntennaPod-3.13.0-patched.apk /pfad/zu/apktool.jar
```

Das Skript decodiert die APK mit apktool und prüft:

1. FAB und ID im Queue-Layout
2. Content-Beschreibung
3. deutscher String in `values`
4. deutscher String in `values-de`
5. auffindbares `QueueFragment.smali`
6. Hook mit derselben Register wie `return-object` (Root-View, nicht `this`)
7. gemergte Extension
8. `getItemCount`, Leerlisten-Schutz und `smoothScrollToPosition`

Zusätzlich lässt sich der Umfang mit apktool und `diff -rq` gegen eine Decodierung der Original-APK prüfen.

## Durchgeführter Test mit der bereitgestellten APK

Quelle: <https://f-droid.org/repo/de.danoeh.antennapod_3130095.apk>

- `versionName`: **3.13.0**
- `versionCode`: **3130095**
- `minSdk`: **23**, `targetSdk`: **36**
- SHA-256 Original: `61ebc5e7fba80c671e227363dd43b62ee0a1b572a5dcb66593877a9131765b95`
- Build: `./gradlew buildAndroid` — **BUILD SUCCESSFUL**
- Patchlauf mit Morphe Desktop 2.8.0 und `--validate` — **Patch angewendet, keine Fehler**
- `./verify-patched-apk.sh` — **8/8 Prüfungen bestanden**
- SHA-256 der gepatchten APK im finalen Testlauf: `88d88c06e18b928982b7e1f6d80a891bd5bae768098ce4048a3de11408b46f75` (Signatur und Zeitstempel können weitere Builds verändern)

Diff Original ↔ gepatcht:

- Geändert: `queue_fragment.xml`, `ids.xml`, `public.xml`, `strings.xml`, `values-de/strings.xml`
- `AndroidManifest.xml` und `lib/`: identisch
- Nach Entfernen von `.line`- und Leerzeilen enthält `QueueFragment.smali` **genau eine zusätzliche Anweisung**:
  `invoke-static {p1}, Lapp/queuefab/extension/QueueScrollToEndExtension;->attachToQueueView(Landroid/view/View;)V`
- Original: 8427 Smali-Klassen; gepatcht: 8426 unveränderte Klassen plus die eine modifizierte `QueueFragment`-Klasse plus vier Extension-Klassen
- Morphe schreibt die Baseline-Profile unter `assets/dexopt/` neu; das ist ein Nebeneffekt des Patchers.

**Grenze des Tests:** Die Klicklogik und der Leerlisten-Schutz wurden statisch im erzeugten Bytecode verifiziert. Ein interaktiver Lauf auf einem Android-Gerät oder Emulator wurde in der Sandbox nicht durchgeführt.

## Projektstruktur

```text
patches/src/main/kotlin/app/queuefab/patches/
├── shared/Constants.kt
└── antennapod/queue/
    ├── Fingerprints.kt
    └── QueueScrollToEndPatch.kt
extensions/extension/src/main/java/app/queuefab/extension/
└── QueueScrollToEndExtension.java
verify-patched-apk.sh
```

## Anpassen

- Label: `DESCRIPTION_STRING_TEXT` in `QueueScrollToEndPatch.kt` ändern.
- Icon: `app:srcCompat` im selben Patch auf ein vorhandenes `@drawable/...` setzen.
- Andere AntennaPod-Version: `Constants.kt` und bei Bedarf `Fingerprints.kt` anpassen und erneut mit `--validate` testen.

## Offene Punkte

- Interaktiver Gerätetest: Button sichtbar, Scroll zum letzten Eintrag, leere Playlist ohne Aktion, Mehrfachauswahl ohne Überdeckung.
- Morphe Desktop signiert hier nur mit **APK Signature Scheme v2** (`CN=Morphe`): Installation ab Android 7/API 24. Für API 23 wäre zusätzlich v1 nötig, etwa durch Nachsignieren mit `apksigner sign --v1-signing-enabled true`.
- Der deutsche Text steht bewusst auch in der Default-`strings.xml`, damit die geforderte Content-Beschreibung unabhängig von der Gerätesprache erscheint.

## Lizenz

GPLv3, siehe [LICENSE](LICENSE). Basiert auf dem [Morphe-Patches-Template](https://github.com/MorpheApp/morphe-patches-template). Nicht mit AntennaPod oder dem Morphe-Projekt verbunden.
