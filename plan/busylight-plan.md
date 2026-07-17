# Busy Light – macOS App: Implementierungsplan

Ziel: Eine native macOS-Menüleisten-App, die im **Applications-Ordner** landet, erkennt, wann das Mikrofon aktiv genutzt wird (= man ist in einem Call), und darüber ein externes Busy-Light per HTTP auf **Rot** (besetzt) bzw. **Grün** (frei) schaltet. Zusätzlich volle **manuelle Steuerung**.

Dieser Plan ist als Auftrag für Claude Code gedacht. Die technischen Kern-Entscheidungen sind bereits getroffen — bitte an den beschriebenen Ansatz halten und nicht durch Pegel-/Audio-Sampling ersetzen.

---

## 1. Kern-Designentscheidungen (nicht abweichen)

- **Erkennung über CoreAudio-Property, nicht über Audiodaten.** Verwendet wird `kAudioDevicePropertyDeviceIsRunningSomewhere`. Diese Property sagt, ob *irgendein* Prozess das Input-Device gerade offen hält.
- **Keine Mikrofon-Berechtigung (TCC) anfordern.** Das Auslesen der Property braucht keinen Mic-Zugriff, weil keine Samples gelesen werden. Dadurch entsteht auch keine orange Aufnahme-Anzeige. **Niemals `AVCaptureDevice`/`AVAudioEngine` o. ä. zum Aufnehmen verwenden.**
- **App-unabhängig.** Die Property arbeitet auf Geräte-Ebene → Teams, Zoom, Tuple, Slack, Discord, FaceTime, Meet-im-Browser etc. lösen alle aus, ohne dass eine App-Liste gepflegt werden muss.
- **Mute-immun.** Software-Mute in Call-Apps schließt das Device nicht, sondern verwirft die Samples intern. Das Device bleibt „running", also bleibt es korrekterweise Rot. Kein Sonderfall nötig.
- **ODER über ALLE Input-Devices**, nicht nur das Default-Device. Ein Call kann auf einem anderen Device laufen, oder das Device wird mitten im Call gewechselt (Headset einstecken).

---

## 2. Funktionsumfang

### 2.1 Automatik-Modus (Standard)
- Überwacht alle Input-Devices.
- `busy = ODER über alle Input-Devices (IsRunningSomewhere)`.
- Flanke idle→busy → **Rot-Endpunkt**.
- Flanke busy→idle → **Grün-Endpunkt**.
- Mit Debounce (siehe §5).

### 2.2 Manueller Modus
Der Nutzer kann jederzeit übersteuern. Manuelle Aktionen schalten die Automatik ab (`autoMode = false`) und rufen direkt den zugehörigen Endpunkt:
- **Rot setzen** → Rot-Endpunkt
- **Grün setzen** → Grün-Endpunkt
- **Licht einschalten (aktivieren)** → Activate-Endpunkt
- **Licht ausschalten (deaktivieren)** → Deactivate-Endpunkt

„Zurück zu Automatik" reaktiviert `autoMode`, wertet sofort den aktuellen Mic-Zustand neu aus und setzt das Licht entsprechend (Reconciliation).

### 2.3 Automatik an/aus
Ein Toggle „Automatische Erkennung" steuert, ob die App überhaupt auf das Mikrofon reagiert. Aus = reiner Manuell-Betrieb.

---

## 3. Endpunkte (konfigurierbar)

Vier per HTTP aufrufbare Endpunkte, alle in den Einstellungen als URL hinterlegbar. Methode/Body ebenfalls konfigurierbar (Default: `POST`, leerer Body — anpassbar, falls die Ziel-Endpunkte GET oder einen JSON-Body erwarten).

| Zweck                     | Verwendung (Auto)        | Verwendung (Manuell)      |
|---------------------------|--------------------------|---------------------------|
| **Rot** (besetzt)         | bei idle→busy            | Button „Rot setzen"       |
| **Grün** (frei)           | bei busy→idle            | Button „Grün setzen"      |
| **Activate** (Licht an)   | –                        | Button „Licht einschalten"|
| **Deactivate** (Licht aus)| –                        | Button „Licht ausschalten"|

Anforderungen an den HTTP-Client:
- `URLSession`, asynchron, non-blocking.
- Timeout (z. B. 5 s), Fehler werden geloggt, aber crashen die App **nicht**.
- Optional: 1–2 Retries bei Netzwerkfehler.
- Der zuletzt *gewünschte* Zustand wird gehalten; schlägt ein Call fehl, wird er beim nächsten Zustandswechsel bzw. per Retry erneut versucht (kein stilles Auseinanderlaufen von App-Zustand und Licht).

---

## 4. Mikrofon-Erkennung (CoreAudio-Details)

Umsetzung in Swift, direkt gegen die CoreAudio-C-API.

1. **Alle Devices enumerieren:** `kAudioObjectSystemObject` + `kAudioHardwarePropertyDevices`.
2. **Input-Devices herausfiltern:** pro Device `kAudioDevicePropertyStreamConfiguration` mit Input-Scope lesen; nur Devices mit ≥ 1 Input-Kanal behalten.
3. **Pro Input-Device einen Listener** auf `kAudioDevicePropertyDeviceIsRunningSomewhere` registrieren (`AudioObjectAddPropertyListenerBlock`, Scope global).
4. **Hotplug behandeln:** Listener auf `kAudioHardwarePropertyDevices` registrieren. Bei Änderung → alte Listener sauber deregistrieren, neu enumerieren, neu binden.
5. **Zustand berechnen:** Bei jedem Callback `busy = ODER über alle Input-Devices`.
6. Callbacks kommen auf einer Dispatch-Queue → sauber auf Main-Actor synchronisieren, bevor UI/HTTP getriggert wird.

Wichtig: Listener beim Beenden bzw. Re-Enumerieren immer deregistrieren (kein Leak, keine doppelten Callbacks).

---

## 5. Debounce / Entprellung

Kurze Mic-Blips (Benachrichtigungstöne, Diktat-Blitz) sollen nicht flackern. Asymmetrische Defaults, konfigurierbar:

- **idle→busy (Rot):** kurze Verzögerung, z. B. **0,5 s** stabil, dann committen. Filtert Mikro-Blips.
- **busy→idle (Grün):** längere Verzögerung, z. B. **5 s** stabil, dann committen. So springt es zwischen zwei Call-Segmenten oder kurzen Aussetzern nicht fälschlich auf Grün.

Implementierung: Bei Rohzustandswechsel Timer (neu) starten; feuert er und der Rohzustand hält weiterhin an, wird der Zielzustand committet und der Endpunkt gerufen. Ändert sich der Rohzustand vorher wieder, Timer verwerfen.

---

## 6. UI (Menüleisten-App)

- **Menüleisten-App** ohne Dock-Icon: `LSUIElement = true` (bzw. `Application is agent (UIElement)` in Info.plist). SwiftUI `MenuBarExtra` (macOS 13+) bevorzugt; alternativ AppKit `NSStatusItem`.
- **Menüleisten-Icon** spiegelt den Zustand (z. B. gefüllter Kreis rot/grün, hohl bei „aus"/Automatik deaktiviert).

Menüaufbau:
```
🔴 Besetzt (Automatik)              ← Statuszeile, read-only
────────────────
☑ Automatische Erkennung           ← Toggle autoMode
────────────────
Rot setzen
Grün setzen
Licht einschalten
Licht ausschalten
Zurück zu Automatik                 ← nur sichtbar/aktiv, wenn manuell übersteuert
────────────────
Einstellungen…                      ← öffnet Settings-Fenster
Beim Login starten                  ← Toggle
────────────────
Beenden
```

Statuszeile zeigt: Besetzt/Frei + ob Automatik oder Manuell, und bei letztem HTTP-Fehler einen dezenten Hinweis.

---

## 7. Einstellungen & Persistenz

Settings-Fenster (SwiftUI) mit:
- 4 Endpunkt-URLs (Rot, Grün, Activate, Deactivate)
- HTTP-Methode + optionaler Body/Header pro Endpunkt (oder global, wenn identisch)
- Debounce-Werte (Rot-Delay, Grün-Delay)
- „Beim Login starten"-Toggle

Persistenz über `UserDefaults`. Sinnvolle Defaults setzen, damit die App auch ohne vollständige Konfiguration nicht crasht (leere URL = Endpunkt wird übersprungen + Log-Hinweis).

---

## 8. Autostart

Login-Item via `SMAppService` (ServiceManagement, macOS 13+) — sauberer als LaunchAgent-Plist und ohne Admin-Rechte. Per Toggle in den Einstellungen ein-/ausschaltbar.

---

## 9. Packaging / „im Applications-Ordner landen"

- Xcode-Projekt, Target: macOS App, minimale Deployment-Version festlegen (macOS 13 empfohlen wegen `MenuBarExtra` + `SMAppService`; falls tiefer nötig, AppKit-Fallback).
- **Signing:** Für den Eigengebrauch reicht „Sign to Run Locally" / Development-Signatur bzw. ad-hoc. Kein Notarisieren nötig, solange die App lokal gebaut und nicht heruntergeladen wird (kein Quarantine-Flag → Gatekeeper meckert nicht).
- **Ablage in /Applications:** Nach dem Build entweder das `.app` aus dem DerivedData/Export-Ordner nach `/Applications` ziehen, oder ein kleines Build-/Export-Skript beilegen, das `xcodebuild` ausführt und das Ergebnis nach `/Applications` kopiert.
- App-Bundle-Metadaten korrekt setzen (Bundle-ID, Name, Icon).

---

## 10. Edge Cases / Robustheit (bitte alle behandeln)

- Kein Input-Device vorhanden (z. B. alles abgesteckt) → als „frei" behandeln.
- Device wird während eines Calls gewechselt → durch Multi-Device-Überwachung + Hotplug-Listener abgedeckt.
- Automatik-Toggle wird umgeschaltet → beim Einschalten sofort Reconciliation gegen aktuellen Mic-Zustand.
- Manueller Override aktiv + Mic-Zustand ändert sich → Licht **nicht** anfassen (Manuell hat Vorrang), bis „Zurück zu Automatik".
- HTTP-Endpunkt nicht erreichbar → loggen, App läuft weiter, Retry/Reconcile beim nächsten Wechsel.
- Beenden der App → Listener deregistrieren; optional konfigurierbar, ob beim Beenden auf Grün gesetzt wird.
- Doppelte/verpasste Callbacks → immer den frisch berechneten ODER-Zustand als Wahrheit nehmen, nicht inkrementell zählen.

---

## 11. Vorgeschlagene Projektstruktur

```
BusyLight/
  BusyLightApp.swift          // @main, MenuBarExtra, App-Lifecycle
  MicMonitor.swift            // CoreAudio: Enumeration, Listener, Hotplug, busy-Berechnung
  Debouncer.swift             // asymmetrische Entprellung
  LightController.swift       // HTTP-Calls, hält gewünschten Zustand, Retry
  AppState.swift              // ObservableObject: autoMode, manueller Override, aktueller Zustand
  SettingsView.swift          // Endpunkt-URLs, Methoden, Debounce, Login-Item
  MenuContentView.swift       // Menüinhalt
  LoginItem.swift             // SMAppService-Wrapper
  Info.plist                  // LSUIElement = true
```

---

## 12. Testcheckliste

- [ ] Teams-Call starten → wird Rot; Call verlassen → wird Grün.
- [ ] Zoom / Tuple / Meet-im-Browser → ebenfalls Rot (App-Unabhängigkeit).
- [ ] Im Call muten → bleibt Rot.
- [ ] Mitten im Call USB-Headset einstecken → bleibt Rot (Device-Wechsel).
- [ ] Kurzes Diktat / Systemton → kein Flackern (Debounce greift).
- [ ] Manuell Rot/Grün/An/Aus → ruft jeweils korrekten Endpunkt, Automatik pausiert.
- [ ] „Zurück zu Automatik" → gleicht sofort an realen Mic-Zustand an.
- [ ] Endpunkt-URL falsch/offline → App läuft stabil weiter, Fehler geloggt.
- [ ] Autostart-Toggle → App startet nach Reboot/Relogin.
- [ ] App liegt in /Applications, startet ohne Gatekeeper-Blockade, kein Mic-Berechtigungs-Dialog, keine orange Anzeige.

---

## 13. Empfohlene Baureihenfolge

1. Xcode-Projekt als Menüleisten-App (`LSUIElement`), leeres Menü, in /Applications lauffähig.
2. `MicMonitor` mit Multi-Device-Enumeration + Listenern; Zustand nur ins Log.
3. Hotplug-Listener ergänzen.
4. `LightController` mit den 4 konfigurierbaren Endpunkten (fürs Erste hartcodierte Test-URLs).
5. Automatik-Logik + `Debouncer` verdrahten.
6. Menü mit Statuszeile, Automatik-Toggle, manuellen Buttons, „Zurück zu Automatik".
7. Settings-Fenster + `UserDefaults`-Persistenz.
8. Login-Item via `SMAppService`.
9. Edge Cases + Testcheckliste durchgehen.
