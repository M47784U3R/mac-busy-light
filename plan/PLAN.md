# Busy Light – Status

Ursprünglicher Plan: [busylight-plan.md](busylight-plan.md).

## Umsetzungsstand: fertig

Alle Bausteine aus dem ursprünglichen Plan sind implementiert (`BusyLight/Sources/`):
`MicMonitor`, `Debouncer`, `LightController`, `AppState`, `SettingsStore`,
`LocalizationManager`, `LoginItem`, `MenuContentView`, `SettingsView`, `AboutView`,
`BusyLightApp`.

## Erweiterung gegenüber dem ursprünglichen Plan

Auf Nutzerwunsch zusätzlich umgesetzt (nicht im ursprünglichen Plan enthalten):

- **Status-Endpunkt** (`SettingsStore.statusEndpoint`, GET): fragt den aktuellen
  Ist-Zustand des Lichts ab. Format übernommen von der Schwester-Implementierung
  fürs Stream Deck (`~/Dev/busy-light-control`): `{"status": "on"|"off", "red"?, "green"?, "blue"?}`.
- **Farbiges Menüleisten-Icon** (rot/grün/grau): spiegelt den per Status-Endpunkt
  abgefragten Ist-Zustand, nicht nur den vom Automatik-/Manuell-Modus gewünschten
  Zustand. Fällt auf den gewünschten Zustand zurück (`.unknown`), wenn kein
  Status-Endpunkt konfiguriert ist oder die Antwort nicht auswertbar ist.
- **Periodisches Polling** (`SettingsStore.statusPollInterval`, Default 30s) plus
  Sofort-Refresh nach jedem gesendeten Kommando.
- **Abwesend-Button/-Endpunkt** (`SettingsStore.awayEndpoint`, `AppState.manualSetAway()`):
  fünfter Endpunkt neben Rot/Grün/Activate/Deactivate, eigener Menüpunkt "Abwesend setzen".
  Menüleisten-Icon zeigt Blau, wenn der Status-Endpunkt einen hohen Blau-Kanal meldet
  (`LightIconState.blue`).
- **URL-Validierung in den Einstellungen**: jedes Endpunkt-Feld akzeptiert nur leere
  oder syntaktisch gültige http(s)-URLs (`EndpointConfig.isValidHTTPURL`), inkl. Erkennung
  doppelt eingefügter URLs (z. B. durch mehrfaches Cmd+V). Ungültige Eingaben zeigen eine
  Fehlermeldung und werden nicht gespeichert — der zuletzt gültige Wert bleibt aktiv.
- **"Development"-Tab in den Einstellungen**: zeigt das In-App-Log (`AppLogger`, zuletzt
  500 Zeilen) lesbar an, mit "Löschen"-Button. `LightController` und `LoginItem` loggen
  dorthin statt (nur) nach `print()`.
- **Nur eine Instanz gleichzeitig**: `BusyLightApp.init()` beendet sich sofort
  (`exit(0)`), wenn beim Start bereits ein Prozess mit derselben Bundle-ID läuft.

Siehe `LightController.LightIconState`, `AppState.refreshStatus()`, `AppState.manualSetAway()`,
`AppLogger`, `SettingsView.ValidatedURLField`.

## Tests

- 34 Unit-/Integrationstests (`BusyLightTests/`) – Debouncer, LightController inkl.
  Retry/Status-Fetch/Away, AppState-Verdrahtung, URL-Validierung, AppLogger,
  Lokalisierungs-Vollständigkeit (DE/EN/ES/IT/FR).
- 9 UI-Tests (`BusyLightUITests/`) – Menüaufbau (inkl. Abwesend), Settings-Fenster,
  About-Fenster, Sprachauswahl, manueller Override, ungültige URL zeigt Fehler,
  Development-Tab. `MenuBarExtra`-Menüeinträge lassen sich unter XCUITest weder
  klicken noch per Tastatur auswählen (AppKit meldet degenerierte AX-Frames, NSMenus
  Tracking-Loop bekommt synthetische Events nicht) — dafür gibt es `-uitest-*`
  Launch-Argument-Hooks (`MenuContentView.handleUITestLaunchArguments`), die denselben
  Code-Pfad wie ein echter Klick auslösen.
- Das Settings-Fenster merkt sich den zuletzt gewählten Tab über App-Neustarts hinweg
  (macOS State Restoration) — UI-Tests müssen den benötigten Tab immer explizit
  anklicken und das Ergebnis verifizieren (`selectSettingsTab` prüft `window.title`
  und klickt bis zu 5× erneut), statt sich auf den Standard-Tab zu verlassen.
- Kein CI (auf Nutzerwunsch) – Tests laufen lokal über `xcodebuild test`.

## Build

- `scripts/build.sh` – Release-Build, Installation nach `/Applications`.
- `scripts/run.sh` – baut und startet die App.
- Xcode-Projekt wird aus `project.yml` per `xcodegen generate` erzeugt, `.xcodeproj`
  ist nicht eingecheckt (`.gitignore`).
