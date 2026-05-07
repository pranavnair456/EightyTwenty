# EightyTwenty — Project Context for Claude

A single-user iOS app. Personal use only. **Not** to be generalized, scaled, sold, or modeled after other productivity apps. Every design decision is anti-engagement on purpose.

---

## What this is

The phone is a tool for the user's pillars — now called "processes" in UI text — not a distraction from them. Two surfaces:

- **The app itself** — a small SwiftUI app: first-launch flow + completion screen + settings. Opened rarely.
- **Three widgets** — Status (lock-screen, accessory rectangular), Quote (home, systemMedium), Presence (home, systemMedium). The widgets are the everyday surface; the app is for editing.

Friction is the feature. Anything that would make the app stickier is wrong.

---

## Don't suggest, don't add

These are explicitly rejected by the spec. If you find yourself wanting to add any of them, stop:

- Streaks, streak counters, streak protection, "don't break the chain" anything
- Notifications originating from this app (push, local, badges)
- Stats, dashboards, graphs, weekly summaries, "insights" screens
- Reward animations, haptics, sounds, color bursts on completion
- Smart Stack participation, `RelevantContext`, `TimelineEntryRelevance`
- Theme/font customization, "personalize" flows
- Social, sharing, leaderboards, accounts, cloud sync, iCloud, CloudKit
- App-blocking / shielding (Family Controls / Screen Time API)
- Apple Watch, Live Activity, Dynamic Island, Control Center widget
- Suggestion engines for quotes/prompts/anything
- Backup, export, import
- Onboarding tutorials beyond the existing functional first-launch setup
- "You haven't opened the app in N days" prompts of any form

If asked to add something on this list, ask the user to confirm explicitly that they're overriding the spec — don't silently comply.

---

## Already-overridden spec rules (deliberate)

These the user *did* override consciously. Don't try to revert them or re-litigate:

| Original rule | Override | Reason |
|---|---|---|
| One widget, one form | Three widgets (Status/Quote/Presence) | Lock-screen rectangular alone was too small to read |
| No home-screen widgets | Quote + Presence are home-screen | Pair with #1 — moved off lock screen for legibility |
| Don't stack quote + prompt | Separate widgets, both visible on home screen | Pair with #1+#2 |
| Reset at midnight | Reset at 4 AM local | User works late; midnight cleared things mid-evening |
| Verbal category | Dropped — Mental / Physical / Social only | Simplification |
| Subtask category | Process category instead; subtasks inherit | Simplification |
| "Pillar" terminology | "Process" in UI text only (internals stay `Pillar`) | User preference |
| "General prompts" name | "Presence Prompts" | Better name for the same concept |
| Daily presence prompt rotation | Saved-location prompts daily, general prompts every 3h | More variety when "anywhere" |

---

## Architecture at a glance

Three Xcode targets via `xcodegen` (no `.xcodeproj` checked in — regenerate with `xcodegen`):

1. **`EightyTwenty`** — the SwiftUI app. Owns all writes. Sources in `App/` + `Shared/`.
2. **`EightyTwentyWidget`** — WidgetKit extension. Read-only. Sources in `Widget/` + `Shared/`.
3. **`EightyTwentyTests`** — Swift Testing tests for date math. Sources in `Tests/`.

Both runtime targets share `Shared/` (compiled into each separately, not as a package) and the same App Group container `group.com.pranavnair.eightytwenty`.

**Single-writer pattern:**
- App writes to SwiftData store + writes/updates the singleton `WidgetSnapshot` row
- App calls `SnapshotRecomputer.recompute(in:)` from every state-mutating code path; that triggers `WidgetCenter.shared.reloadAllTimelines()`
- Widget extension opens the SwiftData store **read-only** and reads only the snapshot (plus general prompts list, which it queries directly for time-slotted rotation)

**Why:** SwiftData cross-process writes are unsafe. Widget extensions have a tight memory budget (~30 MB) and execution budget (sub-second). Single writer + denormalized read = safe and cheap.

---

## Data model

All `@Model` classes in `Shared/Models/`. Key types:

- **`Pillar`** — top-level container. `name`, `sortOrder`, `categoryRaw: String?` (Mental/Physical/Social/nil), `subtasks: [Subtask]`. UI calls these "Processes."
- **`Subtask`** — atomic action. `name`, `categoryRaw: String` (legacy, defaulted to `mental` for new — *not surfaced in UI anymore*; pillar.category is what matters), `cadenceData: Data` (Codable enum stored as JSON), `pillar: Pillar?`, `sortOrder`, `completions: [Completion]`.
- **`Completion`** — one check-off. `subtask: Subtask?`, `periodKey: String`, `completedAt: Date`.
- **`Quote`** — daily anchor lines. `text`, `sortOrder`.
- **`SavedLocation`** — region-monitored place. `name`, `latitude`, `longitude`, `radiusMeters`, `prompts: [LocationPrompt]`.
- **`LocationPrompt`** — presence-aware prompt. **`location == nil` means general/anywhere prompt** (used by the Presence widget when the user is not inside any saved region).
- **`WidgetSnapshot`** — singleton denormalized row. Only read by the widget; only written by `SnapshotRecomputer`.

### Cadence

```swift
enum Cadence: Codable {
    case daily
    case specificDays(Set<Weekday>)
    case weekly
}
```

Stored in `Subtask.cadenceData` as JSON. SwiftData can't introspect enums with associated `Set<Weekday>` values, hence the JSON column with computed accessor in `Subtask`.

### Period keys

Both `PeriodKey.daily(for:)` and `WeekKey.current(now:)` route through `DailyReset.logicalDay(for:)` for the 4 AM rollover. Format: `"YYYY-MM-DD"`. For weekly keys, the date is the **Sunday** that begins the week.

---

## The four invariants — don't break these

1. **Single writer.** Only the app writes to SwiftData. Widget is `readOnly: true`. Don't add writes from the widget.
2. **All date logic goes through `DailyReset.logicalDay`.** If you compute a date-dependent thing without it, you'll have inconsistent rollover behavior. The 4 AM hour is a single constant; respect it.
3. **`SnapshotRecomputer.recompute(in:)` after every state change.** Add a subtask, toggle a completion, edit a quote, change a location — all of these MUST call recompute. The widget will go stale otherwise.
4. **Widget tap routing goes through `OpenCompletionIntent`.** Don't add new deep-link schemes. The intent posts `Notification.Name.openEightyTwentyCompletion`; `CompletionScreen` listens and dismisses any open settings sheet.

---

## Common commands

### Regenerate Xcode project (after editing project.yml or adding files)

```bash
cd /Users/pranavnair/Desktop/EightyTwenty
xcodegen
```

### Build for the simulator

```bash
xcodebuild -project EightyTwenty.xcodeproj -scheme EightyTwenty \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -configuration Debug CODE_SIGN_IDENTITY="-" build
```

### Build + install on the user's iPhone

```bash
xcodebuild -project EightyTwenty.xcodeproj -scheme EightyTwenty \
  -destination 'id=<your-device-id>' \
  -configuration Debug -allowProvisioningUpdates build

APP_PATH=$(ls -d /Users/pranavnair/Library/Developer/Xcode/DerivedData/EightyTwenty-*/Build/Products/Debug-iphoneos/EightyTwenty.app | head -1)
xcrun devicectl device install app --device <your-device-id> "$APP_PATH"
```

`-allowProvisioningUpdates` is required for non-interactive provisioning profile creation/refresh.

### Run tests

```bash
xcodebuild -project EightyTwenty.xcodeproj -scheme EightyTwenty \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -configuration Debug CODE_SIGN_IDENTITY="-" \
  -only-testing:EightyTwentyTests test
```

### Reset user data (force first-launch flow again)

```bash
xcrun devicectl device uninstall app --device <your-device-id> com.pranavnair.eightytwenty
# then re-run the install command above
```

---

## Known gotchas

- **Widget on iOS simulator with ad-hoc signing crashes** with `XPC_MISUSE_FAULT` during ExtensionKit bootstrap. The widget binary, Info.plist, and entitlements are all correct — this is a Xcode 26 simulator quirk for unsigned extensions. The widget runs fine on the physical iPhone with the user's paid Apple Developer Program signing. **Do widget testing on device, not simulator.**

- **Provisioning profiles last 1 year (paid Apple Developer Program).** If a profile does expire, rebuild with `-allowProvisioningUpdates` and reinstall — `xcodebuild` mints a fresh 1-year profile on the next build. Team ID `<your-team-id>` and bundle IDs are unchanged across renewals, so the install is in place and the App Group container survives. (Pre-2026-05-01 history: the team was a free Personal Team, which capped profiles at 7 days and caused weekly "App Unavailable" failures — that gotcha is gone.)

- **Schema-change auto-wipe.** `Shared/SharedContainer.swift` has a defensive fallback: if `ModelContainer` initialization fails (typically a non-trivially-migratable schema change), it deletes the App Group store files and rebuilds. The user loses their data once. Tell them before making schema-incompatible changes; prefer additive-only schema edits (new optional fields) which migrate automatically.

- **Region-monitor latency 1–5 minutes** (Apple-imposed). The Presence widget's at-location swap won't be instant when the user enters a region.

- **Region cap = 20 saved locations** per app. Enforced in `LocationsEditor.regionLimit`.

- **`SubtaskRow` insertion vs deletion observation asymmetry.** SwiftData's inverse-relationship cache propagates deletions but not always insertions. The row uses a `@State refreshToken` bumped after every toggle to force re-evaluation. Don't remove that token without testing both check and uncheck paths.

- **Subtask category vs process category.** UI dropped per-subtask category; the per-category breakdown on the Status widget keys off `pillar.category`. `Subtask.categoryRaw` still exists for migration safety. Subtasks whose process has no category yet contribute to the daily fraction but not to the per-category breakdown.

- **AppIcon is a placeholder.** No 1024 image; iOS shows the default placeholder. Spec discourages design flourishes — leave it unless asked.

---

## File map

```
EightyTwenty/
├── App/
│   ├── EightyTwentyApp.swift                # @main; ModelContainer init; RegionMonitor.start on launch
│   ├── Info.plist                           # location strings, eightytwenty:// URL scheme, BG task IDs
│   ├── EightyTwenty.entitlements            # App Group: group.com.pranavnair.eightytwenty
│   ├── Assets.xcassets/                     # AppIcon (placeholder), AccentColor
│   ├── Location/
│   │   └── RegionMonitor.swift              # CLLocationManager + region sync; @MainActor singleton
│   ├── Snapshot/
│   │   └── SnapshotRecomputer.swift         # the only writer of WidgetSnapshot; called on every mutation
│   └── Views/
│       ├── RootView.swift                   # FirstLaunchFlow vs CompletionScreen routing (gated by @AppStorage)
│       ├── FirstLaunchFlow.swift            # 4-step setup wizard
│       ├── CompletionScreen.swift           # main screen — Daily/Weekly toggle, SubtaskRow tap-to-toggle
│       └── Settings/
│           ├── SettingsRoot.swift           # settings list + Setup help page (Focus/Lock/Home widget docs)
│           ├── PillarsEditor.swift          # processes editor with category sections + inline category picker
│           ├── SubtaskEditor.swift          # subtask form (no category picker)
│           ├── QuotePoolEditor.swift        # quote CRUD
│           ├── GeneralPromptsEditor.swift   # presence prompts (LocationPrompts with location == nil)
│           └── LocationsEditor.swift        # saved locations + LocationFormFields shared component (geocoding)
├── Widget/
│   ├── EightyTwentyWidget.swift             # WidgetBundle: StatusWidget + QuoteWidget + PresenceWidget
│   ├── WidgetEntry.swift                    # one entry shape feeds all three views
│   ├── WidgetProvider.swift                 # 3-hour multi-entry timeline; reads snapshot + general prompts
│   ├── StatusWidgetView.swift               # lock-screen rectangular; per-category counts in green
│   ├── QuoteWidgetView.swift                # home-screen quote
│   ├── PresenceWidgetView.swift             # home-screen presence prompt with optional corner location label
│   ├── Info.plist                           # NSExtensionPointIdentifier = com.apple.widgetkit-extension
│   └── EightyTwentyWidget.entitlements      # App Group (matches app)
├── Shared/
│   ├── Models/                              # all @Model classes (Pillar, Subtask, Completion, Quote, ...)
│   ├── Cadence.swift
│   ├── Category.swift                       # mental / physical / social
│   ├── CategoryCount.swift                  # Codable struct used inside snapshot
│   ├── DailyReset.swift                     # 4 AM rollover constant + helpers — invariant #2
│   ├── Notifications.swift                  # Notification.Name.openEightyTwentyCompletion
│   ├── OpenCompletionIntent.swift           # widget tap → app routing — invariant #4
│   ├── PeriodKey.swift
│   ├── SharedContainer.swift                # SwiftData container + App Group defaults + wipe fallback
│   ├── WeekKey.swift                        # Sun-anchored week key
│   └── Weekday.swift
├── Tests/
│   ├── PeriodKeyTests.swift                 # incl. 4 AM rollover boundary tests
│   └── WeekKeyTests.swift                   # incl. DST, year boundary tests
├── project.yml                              # xcodegen config (Team ID, deployment target, target deps)
├── README.md                                # short human-facing build instructions
└── CLAUDE.md                                # this file
```

---

## Identity / signing facts

- **Apple ID:** `<your-apple-id>` (Apple Developer Program member; team `<your-team-id>` upgraded from free Personal Team to paid program in late April 2026 — profiles now last 1 year)
- **Development Team ID:** `<your-team-id>` (set in `project.yml`)
- **Signing certificate:** `Apple Development: <your-apple-id> (<your-cert-id>)` in login keychain
- **Bundle IDs:** `com.pranavnair.eightytwenty` (app), `com.pranavnair.eightytwenty.widget` (widget), `com.pranavnair.eightytwenty.tests` (tests)
- **App Group:** `group.com.pranavnair.eightytwenty`
- **URL scheme:** `eightytwenty://` (`com.pranavnair.eightytwenty.deeplink`)
- **iOS deployment target:** 18.0
- **Toolchain:** Xcode 26.4, Swift 6.0
- **User's iPhone:** iPhone 16 Pro Max, device ID `<your-device-id>`, paired wirelessly to this Mac

---

## When the user asks to add a feature

1. Check the "Don't suggest, don't add" list above. If it's there, surface that fact and ask for explicit override.
2. Check the "Already-overridden" list. If it's a *further* override, document the reasoning in commit message.
3. Default to additive schema changes (new optional fields). They migrate without wiping the user's data.
4. Always call `SnapshotRecomputer.recompute(in: context)` after any user-facing state change.
5. Always test the widget on the device, not the simulator.
6. Commit per logical milestone with a message that explains the *why*, not the *what*.
