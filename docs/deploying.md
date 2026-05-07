# Deploying an iOS app to your iPhone (free Apple ID, command-line)

A recipe for getting a Swift iOS app onto your physical iPhone without paying $99/year for Apple's Developer Program. Works for SwiftUI or UIKit, any data layer, any project structure. Drop this into a fresh Claude session as context for a new project.

---

## What you'll need

- A Mac with **Xcode** installed (Mac App Store)
- Your Apple ID added to **Xcode → Settings → Accounts** (it'll show as "Personal Team")
- An iPhone signed in with the same Apple ID
- Homebrew (for `xcodegen`, optional but recommended): `brew install xcodegen`

## One-time iPhone setup

1. **Connect via USB once** to bond the device to the Mac.
2. Open **Xcode → Window → Devices and Simulators**, select your phone, check **"Connect via network"**. Future installs work over Wi-Fi.
3. On the phone: **Settings → Privacy & Security → Developer Mode → ON** (requires a restart). This is iOS 16+; without it, sideloaded apps refuse to launch.
4. Find your device ID: `xcrun devicectl list devices` — that long UUID is what `xcodebuild` and `devicectl` use.

## Project layout — pick one

**Option A: Xcode GUI (simplest).** File → New → Project → iOS → App. Xcode creates `MyApp.xcodeproj` with one source folder, picks defaults. Skip the `xcodegen` section below; jump to **Build + install**.

**Option B: `xcodegen` (declarative, project-file out of git).** `xcodegen` generates `.xcodeproj` from a YAML file. Better for keeping diffs clean and for letting Claude (or any tool) reason about project structure programmatically.

Create `project.yml` at the repo root. Minimum viable example:

```yaml
name: MyApp
options:
  deploymentTarget:
    iOS: "17.0"                            # raise/lower as your project needs
settings:
  base:
    DEVELOPMENT_TEAM: ABCDEFGHIJ           # ← your team ID, find in Xcode → Settings → Accounts
    CODE_SIGN_STYLE: Automatic
    PRODUCT_BUNDLE_IDENTIFIER: com.you.myapp
targets:
  MyApp:
    type: application
    platform: iOS
    sources: [Sources]                     # rename to wherever your .swift files live
    info:
      path: Sources/Info.plist
      properties: { UILaunchScreen: {} }
```

Run `xcodegen` to materialize `MyApp.xcodeproj`. Re-run after editing `project.yml` or adding/removing source files.

## Build + install

```bash
DEVICE_ID=<your-device-id>
PROJECT=MyApp

# Build
xcodebuild -project $PROJECT.xcodeproj -scheme $PROJECT \
  -destination "id=$DEVICE_ID" \
  -configuration Debug \
  -allowProvisioningUpdates build

# Install — pick the FRESHEST DerivedData folder (use ls -dt, NOT ls -d | head -1)
APP_PATH=$(ls -dt ~/Library/Developer/Xcode/DerivedData/$PROJECT-*/Build/Products/Debug-iphoneos/$PROJECT.app | head -1)
xcrun devicectl device install app --device $DEVICE_ID "$APP_PATH"
```

`-allowProvisioningUpdates` lets Xcode auto-create / refresh the dev cert and provisioning profile non-interactively.

## First launch — trust the cert

The first time you launch the app on the phone, iOS will show "Untrusted Developer." On the phone:

**Settings → General → VPN & Device Management → tap your Apple ID → Trust**

Only needed once per Apple-ID-on-device.

## The 7-day expiry

Free Personal Team certs expire after **7 days**. The app will refuse to launch with no clear error. Just re-run the build + install commands above; iOS silently overwrites. Set a calendar reminder if you don't want to forget.

## If you're shipping a widget extension too

- Define a second target in `project.yml` with `type: app-extension` and `INFOPLIST_KEY_NSExtensionPointIdentifier: com.apple.widgetkit-extension`. (In the Xcode-GUI flow: File → New → Target → Widget Extension.)
- Both targets get an `.entitlements` file with the same App Group, e.g. `group.com.you.myapp`. App Groups give the app and widget a shared container for whatever they need to pass between them — UserDefaults entries, files, SwiftData/Core Data stores, etc.
- **Test widgets on a physical device, not the simulator** — Xcode's iOS simulator has a long-standing crash with unsigned WidgetKit extensions (`XPC_MISUSE_FAULT`). On a paired iPhone with Personal Team signing they run fine.

## Gotchas to remember

- **Multiple DerivedData folders**: if you've tried different signing configs over time, you'll end up with two `DerivedData/MyApp-*` folders. `ls -d | head -1` returns the alphabetical first, NOT the freshest — silently installs a stale binary. Always `ls -dt` (sort by mtime).
- **Free tier limits**: Personal Team can install on max 3 devices simultaneously, no push notifications, no in-app purchase, no TestFlight/App Store distribution. The moment you need any of those → $99/year Apple Developer Program.
- **Find your team ID**: Xcode → Settings → Accounts → Manage Certificates → the team ID is in the parenthesis next to "Apple Development."
- **SwiftData schema migrations** *(only if you're using SwiftData)*: adding/renaming `@Model` fields can cause Apple's auto-migration to fail and wipe the local store on next launch. Treat schema changes as additive-only (new optional fields) where possible, or build a defensive wipe-and-rebuild fallback. Skip this gotcha entirely if your data layer is plain files, UserDefaults, SQLite, or a backend.

---

## Reusable shell template

Save this as `scripts/install.sh` in any new project, fill in the two variables at the top, and you've got a one-command device install:

```bash
#!/usr/bin/env bash
set -euo pipefail

DEVICE_ID="<paste-from-devicectl-list>"
PROJECT="MyApp"

xcodebuild -project "$PROJECT.xcodeproj" -scheme "$PROJECT" \
  -destination "id=$DEVICE_ID" \
  -configuration Debug \
  -allowProvisioningUpdates build

APP_PATH=$(ls -dt ~/Library/Developer/Xcode/DerivedData/$PROJECT-*/Build/Products/Debug-iphoneos/$PROJECT.app | head -1)
echo "Installing: $APP_PATH (built: $(stat -f '%Sm' "$APP_PATH/$PROJECT"))"

xcrun devicectl device install app --device "$DEVICE_ID" "$APP_PATH"
```

Then `chmod +x scripts/install.sh && ./scripts/install.sh`.
