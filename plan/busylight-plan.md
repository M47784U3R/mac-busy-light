# Busy Light – macOS App: Implementation Plan

Goal: a native macOS menu bar app that lives in the **Applications folder**, detects when the microphone is actively in use (= you're in a call), and switches an external busy light via HTTP to **red** (busy) or **green** (free) accordingly. Plus full **manual control**.

This plan is written as a brief for Claude Code. The core technical decisions are already made — please stick to the described approach rather than replacing it with level/audio sampling.

---

## 1. Core design decisions (do not deviate)

- **Detection via CoreAudio property, not audio data.** Uses `kAudioDevicePropertyDeviceIsRunningSomewhere`. This property reports whether *any* process currently has the input device open.
- **No microphone permission (TCC) requested.** Reading the property doesn't need mic access, since no samples are read. This also means no orange recording indicator. **Never use `AVCaptureDevice`/`AVAudioEngine` or similar for actual recording.**
- **App-independent.** The property operates at the device level → Teams, Zoom, Tuple, Slack, Discord, FaceTime, Meet in the browser, etc. all trigger it without maintaining an app list.
- **Mute-immune.** Software mute in call apps doesn't close the device, it just discards the samples internally. The device stays "running", so it correctly stays red. No special case needed.
- **OR across ALL input devices**, not just the default device. A call might run on a different device, or the device might be switched mid-call (plugging in a headset).

---

## 2. Feature scope

### 2.1 Automatic mode (default)
- Monitors all input devices.
- `busy = OR across all input devices (IsRunningSomewhere)`.
- idle→busy edge → **red endpoint**.
- busy→idle edge → **green endpoint**.
- With debounce (see §5).

### 2.2 Manual mode
The user can override at any time. Manual actions turn automatic mode off (`autoMode = false`) and call the corresponding endpoint directly:
- **Set red** → red endpoint
- **Set green** → green endpoint
- **Turn light on (activate)** → activate endpoint
- **Turn light off (deactivate)** → deactivate endpoint

"Back to automatic" re-enables `autoMode`, immediately re-evaluates the current mic state, and sets the light accordingly (reconciliation).

### 2.3 Automatic on/off
An "Automatic detection" toggle controls whether the app reacts to the microphone at all. Off = manual-only operation.

---

## 3. Endpoints (configurable)

Four HTTP-callable endpoints, all configurable as URLs in Settings. Method/body are also configurable (default: `POST`, empty body — adjustable in case target endpoints expect GET or a JSON body).

| Purpose                    | Used by (auto)           | Used by (manual)          |
|-----------------------------|--------------------------|---------------------------|
| **Red** (busy)               | on idle→busy              | "Set red" button           |
| **Green** (free)             | on busy→idle              | "Set green" button         |
| **Activate** (light on)      | –                          | "Turn light on" button     |
| **Deactivate** (light off)   | –                          | "Turn light off" button    |

Requirements for the HTTP client:
- `URLSession`, asynchronous, non-blocking.
- Timeout (e.g. 5s), errors are logged but must **not** crash the app.
- Optional: 1–2 retries on network error.
- The last *desired* state is retained; if a call fails, it's retried on the next state change or via retry (no silent drift between app state and light).

---

## 4. Microphone detection (CoreAudio details)

Implemented in Swift, directly against the CoreAudio C API.

1. **Enumerate all devices:** `kAudioObjectSystemObject` + `kAudioHardwarePropertyDevices`.
2. **Filter for input devices:** read `kAudioDevicePropertyStreamConfiguration` with input scope per device; keep only devices with ≥ 1 input channel.
3. **Register one listener per input device** on `kAudioDevicePropertyDeviceIsRunningSomewhere` (`AudioObjectAddPropertyListenerBlock`, global scope).
4. **Handle hotplug:** register a listener on `kAudioHardwarePropertyDevices`. On change → cleanly deregister old listeners, re-enumerate, re-bind.
5. **Compute state:** on every callback, `busy = OR across all input devices`.
6. Callbacks arrive on a dispatch queue → synchronize cleanly onto the main actor before triggering UI/HTTP.

Important: always deregister listeners on shutdown/re-enumeration (no leaks, no duplicate callbacks).

---

## 5. Debounce

Short mic blips (notification sounds, dictation flash) shouldn't cause flicker. Asymmetric defaults, configurable:

- **idle→busy (red):** short delay, e.g. **0.5s** stable, then commit. Filters micro-blips.
- **busy→idle (green):** longer delay, e.g. **5s** stable, then commit. This avoids falsely jumping to green between two call segments or brief dropouts.

Implementation: on raw state change, (re-)start a timer; if it fires and the raw state still holds, commit the target state and call the endpoint. If the raw state changes back before that, discard the timer.

---

## 6. UI (menu bar app)

- **Menu bar app** with no dock icon: `LSUIElement = true` (a.k.a. "Application is agent (UIElement)" in Info.plist). SwiftUI `MenuBarExtra` (macOS 13+) preferred; AppKit `NSStatusItem` as an alternative.
- **Menu bar icon** reflects the state (e.g. filled circle red/green, hollow when "off"/automatic disabled).

Menu structure:
```
🔴 Busy (Automatic)                 ← status line, read-only
────────────────
☑ Automatic detection               ← autoMode toggle
────────────────
Set red
Set green
Turn light on
Turn light off
Back to automatic                   ← visible/active only when manually overridden
────────────────
Settings…                           ← opens Settings window
Start at login                      ← toggle
────────────────
Quit
```

The status line shows: busy/free + whether it's automatic or manual, and a subtle hint on the last HTTP error, if any.

---

## 7. Settings & persistence

Settings window (SwiftUI) with:
- 4 endpoint URLs (red, green, activate, deactivate)
- HTTP method + optional body/headers per endpoint (or global, if identical)
- Debounce values (red delay, green delay)
- "Start at login" toggle

Persisted via `UserDefaults`. Set sensible defaults so the app doesn't crash even without full configuration (empty URL = endpoint is skipped + log note).

---

## 8. Autostart

Login item via `SMAppService` (ServiceManagement, macOS 13+) — cleaner than a LaunchAgent plist and doesn't need admin rights. Toggleable in Settings.

---

## 9. Packaging / "lives in the Applications folder"

- Xcode project, target: macOS app, set a minimum deployment version (macOS 13 recommended for `MenuBarExtra` + `SMAppService`; use an AppKit fallback if a lower target is needed).
- **Signing:** for personal use, "Sign to Run Locally" / a development signature or ad-hoc signing is enough. No notarization needed as long as the app is built locally and not downloaded (no quarantine flag → Gatekeeper won't complain).
- **Placing it in /Applications:** after building, either drag the `.app` from DerivedData/the export folder into `/Applications`, or ship a small build/export script that runs `xcodebuild` and copies the result into `/Applications`.
- Set app bundle metadata correctly (bundle ID, name, icon).

---

## 10. Edge cases / robustness (please handle all of these)

- No input device present (e.g. everything unplugged) → treat as "free".
- Device switched mid-call → covered by multi-device monitoring + hotplug listener.
- Automatic toggle flipped → on enabling, immediately reconcile against the current mic state.
- Manual override active + mic state changes → **don't** touch the light (manual takes priority) until "back to automatic".
- HTTP endpoint unreachable → log it, app keeps running, retry/reconcile on next change.
- App quits → deregister listeners; optionally configurable whether to set green on quit.
- Duplicate/missed callbacks → always take the freshly computed OR-state as truth, don't count incrementally.

---

## 11. Suggested project structure

```
BusyLight/
  BusyLightApp.swift          // @main, MenuBarExtra, app lifecycle
  MicMonitor.swift            // CoreAudio: enumeration, listeners, hotplug, busy computation
  Debouncer.swift             // asymmetric debounce
  LightController.swift       // HTTP calls, holds desired state, retry
  AppState.swift              // ObservableObject: autoMode, manual override, current state
  SettingsView.swift          // endpoint URLs, methods, debounce, login item
  MenuContentView.swift       // menu content
  LoginItem.swift             // SMAppService wrapper
  Info.plist                  // LSUIElement = true
```

---

## 12. Test checklist

- [ ] Start a Teams call → turns red; leave the call → turns green.
- [ ] Zoom / Tuple / Meet in browser → also turns red (app independence).
- [ ] Mute during a call → stays red.
- [ ] Plug in a USB headset mid-call → stays red (device switch).
- [ ] Short dictation / system sound → no flicker (debounce holds).
- [ ] Manual red/green/on/off → each calls the correct endpoint, automatic mode pauses.
- [ ] "Back to automatic" → immediately matches the real mic state.
- [ ] Wrong/offline endpoint URL → app keeps running stably, error logged.
- [ ] Autostart toggle → app starts after reboot/relogin.
- [ ] App sits in /Applications, starts without Gatekeeper blocking it, no mic permission dialog, no orange indicator.

---

## 13. Recommended build order

1. Xcode project as a menu bar app (`LSUIElement`), empty menu, runs from /Applications.
2. `MicMonitor` with multi-device enumeration + listeners; state only logged.
3. Add hotplug listener.
4. `LightController` with the 4 configurable endpoints (hardcoded test URLs for now).
5. Wire up automatic logic + `Debouncer`.
6. Menu with status line, automatic toggle, manual buttons, "back to automatic".
7. Settings window + `UserDefaults` persistence.
8. Login item via `SMAppService`.
9. Go through edge cases + test checklist.
