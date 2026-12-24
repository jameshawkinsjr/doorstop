# Doorstop

Doorstop keeps your Mac awake, from the menu bar, where its door is open while it's holding the Mac awake and closed when it isn't. Start a session from the menu (5 minutes to 8 hours, a custom length, or until you end it) and the Mac (and optionally the display) stays awake while it runs; it counts down in the menu bar and plays a sound when it's done.

**Settings…** (in the menu, or ⌘,) opens Doorstop's one window, with three tabs:

- **General**: Launch at login, Show Dock icon (off by default: Doorstop is in the Dock only while the window is open), Show menu bar icon, Automatically update with Check now, and Get beta builds. With both icons off, open Doorstop again (Finder, Spotlight) to get the window back; while it's open, the **Session** menu in the menu bar starts and ends sessions, and so does the Dock icon's menu.
- **Sessions**: Keep display awake, Show countdown in menu bar, and the completion sound.
- **Rules**: the keep-awake rules.

**Rules** keep the Mac awake with no session running. A rule has conditions that must all be true (power: plugged in or on battery; Wi-Fi: joined to any network or to one named network; hours: a time window on chosen days, which may run past midnight) and an action: keep the Mac awake with the screen allowed to sleep, or keep the screen awake. When several enabled rules match, keeping the screen awake wins. Rules use their own action; **Keep display awake** applies to sessions only. macOS only shows the Wi-Fi network name to apps with Location permission, so **Use Current Network** in the rule editor asks for it the first time, and a rule for a named network never matches without it. The old **Keep Awake on Battery** and **Keep Awake on Wi-Fi** settings become rules the first time this version runs.

## Build

Needs macOS 13 or later and Xcode's command line tools (Swift 6).

```sh
./build.sh        # builds "build/Doorstop.app"
./make_dmg.sh     # builds the app and packages "build/Doorstop.dmg"
```

The app is ad-hoc signed, so the first time you open a copy from another Mac, right-click it and choose Open.

`swift test` runs the tests for the keep-awake rules, the menu bar icon and its menu, and the update states the General tab shows. The version is in `VERSION`; the build number is the git commit count, and `build.sh` stamps both into the app.

Pull requests run `swift test` on GitHub's macOS runner (`.github/workflows/ci.yml`).

The window is built on the devonshire-labs UI kit, copied into `Sources/DevonshireKit` (never edit it there). `scripts/sync-kit.sh` copies the current kit in from `$DEVONSHIRE_LABS_DIR` (default `~/Projects/devonshire-labs`); `scripts/sync-kit.sh --check` lists what differs.

## Updates

The app updates itself with [Sparkle](https://sparkle-project.org) from `releases.devonshirelabs.io/doorstop/`. It checks every hour and installs a new build by itself (Doorstop restarts, or waits for a running session to end). The General tab has **Automatically update** (on by default; off means Sparkle asks first) with **Check now** (Sparkle's window), and **Get beta builds** (every merged change instead of only stable releases).

`scripts/release.sh [notes]` publishes the committed code to the beta feed through the devonshire-labs release kit and tags the commit. It first checks the kit copy is current (`scripts/sync-kit.sh --check`) and stops, asking you to run `scripts/sync-kit.sh` and commit, if it isn't. Handoff runs it after every merge that changes the app.

## Mac App Store build

`scripts/store.sh` builds, signs and packages the App Store version (with the settings in `store.conf`). It is the devonshire-labs kit's script, copied in by `scripts/sync-kit.sh`. Its build sets `STORE_BUILD=1`, which leaves out Sparkle and the updater: there are no update rows in Settings, and the App Store does the updating. Signing needs an Apple Distribution and an installer certificate and a provisioning profile at `Resources/embedded.provisionprofile`, none of which are in this repository. `Resources/Doorstop.entitlements` holds the sandbox entitlements.

## License

MIT. See [LICENSE](LICENSE).
