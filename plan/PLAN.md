# Busy Light – Status

Original plan: [busylight-plan.md](busylight-plan.md).

## Implementation status: done

All building blocks from the original plan are implemented (`BusyLight/Sources/`):
`MicMonitor`, `Debouncer`, `LightController`, `AppState`, `SettingsStore`,
`LocalizationManager`, `LoginItem`, `MenuContentView`, `SettingsView`, `AboutView`,
`BusyLightApp`.

## Extensions beyond the original plan

Additionally implemented at the user's request (not part of the original plan):

- **Status endpoint** (`SettingsStore.statusEndpoint`, GET): queries the current
  actual state of the light. Format taken from the sibling implementation
  for the Stream Deck (`~/Dev/busy-light-control`): `{"status": "on"|"off", "red"?, "green"?, "blue"?}`.
- **Colored menu bar icon** (red/green/gray): reflects the actual state
  queried via the status endpoint, not just the state requested by
  automatic/manual mode. Falls back to the desired state (`.unknown`) if no
  status endpoint is configured or the response can't be parsed.
- **Periodic polling** (`SettingsStore.statusPollInterval`, default 30s) plus
  an immediate refresh after every command sent.
- **Away button/endpoint** (`SettingsStore.awayEndpoint`, `AppState.manualSetAway()`):
  a fifth endpoint alongside red/green/activate/deactivate, with its own "Set away"
  menu item. The menu bar icon shows blue when the status endpoint reports a
  high blue channel (`LightIconState.blue`).
- **URL validation in Settings**: every endpoint field accepts only empty
  or syntactically valid http(s) URLs (`EndpointConfig.isValidHTTPURL`), including
  detection of accidentally duplicated URLs (e.g. from pasting with Cmd+V twice).
  Invalid input shows an error message and isn't saved — the last valid value
  stays active.
- **"Development" tab in Settings**: shows the in-app log (`AppLogger`, last
  500 lines) in a readable view, with a "Clear" button. `LightController` and
  `LoginItem` log there instead of (or in addition to) `print()`.
- **Single instance only**: `BusyLightApp.init()` exits immediately
  (`exit(0)`) if a process with the same bundle ID is already running at startup.

See `LightController.LightIconState`, `AppState.refreshStatus()`, `AppState.manualSetAway()`,
`AppLogger`, `SettingsView.ValidatedURLField`.

## Tests

- 34 unit/integration tests (`BusyLightTests/`) – debouncer, light controller
  incl. retry/status-fetch/away, AppState wiring, URL validation, AppLogger,
  localization completeness (DE/EN/ES/IT/FR).
- 9 UI tests (`BusyLightUITests/`) – menu structure (incl. away), Settings window,
  About window, language selection, manual override, invalid URL shows an error,
  Development tab. `MenuBarExtra` menu items can be neither clicked nor selected via
  keyboard under XCUITest (AppKit reports degenerate AX frames, the NSMenu
  tracking loop doesn't receive synthetic events) — for that there are `-uitest-*`
  launch-argument hooks (`MenuContentView.handleUITestLaunchArguments`) that trigger
  the same code path as a real click.
- The Settings window remembers the last-selected tab across app restarts
  (macOS state restoration) — UI tests must always explicitly click the tab
  they need and verify the result (`selectSettingsTab` checks `window.title`
  and clicks up to 5 times again), rather than relying on the default tab.
- No CI (at the user's request) – tests run locally via `xcodebuild test`.

## Build

- `scripts/build.sh` – release build, installs to `/Applications`.
- `scripts/run.sh` – builds and launches the app.
- The Xcode project is generated from `project.yml` via `xcodegen generate`;
  the `.xcodeproj` is not checked in (`.gitignore`).
