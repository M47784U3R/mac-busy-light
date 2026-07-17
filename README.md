# BusyLight

A macOS menu bar app that watches your microphone and drives a busy light
(e.g. a Stream Deck / smart light controlled via HTTP) accordingly — red when
you're on a call, green when you're free.

## Features

- **Automatic mode**: monitors microphone activity and switches the light
  red/green with configurable debounce delays.
- **Manual override**: force red, green, or away from the menu; jump back to
  auto mode anytime.
- **Status polling**: periodically queries a status endpoint to reflect the
  light's real state (red/green/blue/off) in the menu bar icon, not just the
  desired state.
- **Configurable HTTP endpoints**: red, green, away, activate, deactivate,
  and status — each a plain GET request, with URL validation in Settings.
- **Localized**: German, English, Spanish, Italian, French — switchable in
  Settings, follows system language by default.
- **Light/Dark mode**, launch-at-login, and an in-app log for debugging
  (Settings → Development).

## Requirements

- macOS 15+
- Xcode with `xcodegen` installed (`brew install xcodegen`)

## Build & Run

```bash
./scripts/run.sh      # generates project, builds, installs to /Applications, launches
./scripts/build.sh     # build + install only
```

The `.xcodeproj` is generated from `project.yml` and not checked in.

## Tests

```bash
xcodebuild test -scheme BusyLight -project BusyLight.xcodeproj -destination 'platform=macOS'
```

34 unit/integration tests + 9 UI tests covering the debouncer, light
controller (incl. retry/status/away), settings validation, localization
completeness, and the menu/settings/about UI flows.

## Project layout

```
BusyLight/Sources/   App code (AppState, MicMonitor, LightController, Settings, UI)
BusyLight/Resources/ Assets, Info.plist, localization strings
BusyLightTests/       Unit & integration tests
BusyLightUITests/     UI tests
scripts/              build.sh, run.sh
plan/                 Design notes and implementation status
```

See `plan/PLAN.md` for implementation status and design decisions beyond the
original spec.

## License

See [LICENSE](LICENSE).
