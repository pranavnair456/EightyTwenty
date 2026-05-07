# EightyTwenty

A personal iOS app for one user. Lock-screen widget plus a minimal app for tracking pillar-aligned daily and weekly subtasks. Deliberately anticlimactic. No streaks, dashboards, notifications, or reward animations.

Spec lives in the conversation that produced this. Implementation plan lives at `~/.claude/plans/build-spec-personal-prancy-melody.md`.

## Project layout

```
App/        SwiftUI app target — main screen, settings, location monitoring
Widget/     WidgetKit extension — read-only lock-screen widget
Shared/     Sources compiled into both targets — models, container, formatters
project.yml xcodegen config; `EightyTwenty.xcodeproj` is generated, not checked in
```

## Generate the Xcode project

```bash
cd /Users/pranavnair/Desktop/EightyTwenty
xcodegen
open EightyTwenty.xcodeproj
```

Re-run `xcodegen` whenever `project.yml`, source folders, or entitlements change.

## Build from the command line

```bash
xcodebuild -project EightyTwenty.xcodeproj -scheme EightyTwenty \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -configuration Debug CODE_SIGN_IDENTITY="-" build
```

## Known limitation: simulator widget testing

The lock-screen widget extension reliably crashes on launch with `XPC_MISUSE_FAULT` when installed on the iOS 26 simulator with ad-hoc (no-team) code signing. This is an Xcode 26 simulator behaviour, not a defect in this app — the widget binary, Info.plist, and entitlements are correct, and the App-Group SwiftData store is created and accessible at runtime. The widget code will run normally on a real iPhone with a real Apple developer team configured.

To exercise the widget on simulator, set `DEVELOPMENT_TEAM` in `project.yml` to your team ID and re-run `xcodegen`.

The main app is unaffected and runs cleanly on the simulator.
