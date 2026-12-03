# Doorstop

Doorstop keeps your Mac awake, from the menu bar, where its door is open while it's holding the Mac awake and closed when it isn't. Start a session from the menu (5 minutes to 8 hours, a custom length, or until you end it) and the Mac (and optionally the display) stays awake while it runs; it counts down in the menu bar and plays a sound when it's done. It can start at login.

**Rules…** keeps the Mac awake with no session running. A rule has conditions that must all be true (power: plugged in or on battery; Wi-Fi: joined to any network or to one named network; hours: a time window on chosen days, which may run past midnight) and an action: keep the Mac awake with the screen allowed to sleep, or keep the screen awake. When several enabled rules match, keeping the screen awake wins. Rules use their own action; **Keep Display Awake** applies to sessions only. macOS only shows the Wi-Fi network name to apps with Location permission, so **Use Current Network** in the rule editor asks for it the first time, and a rule for a named network never matches without it. The old **Keep Awake on Battery** and **Keep Awake on Wi-Fi** settings become rules the first time this version runs.

## Build

Needs macOS 13 or later and Xcode's command line tools (Swift 6).

```sh
./build.sh        # builds "build/Doorstop.app"
./make_dmg.sh     # builds the app and packages "build/Doorstop.dmg"
```

The app is ad-hoc signed, so the first time you open a copy from another Mac, right-click it and choose Open.

`swift test` runs the tests for the keep-awake rules and the menu icon. The version is in `VERSION`; the build number is the git commit count, and `build.sh` stamps both into the app.

## Updates

The app updates itself with [Sparkle](https://sparkle-project.org) from `releases.devonshirelabs.io/doorstop/`. It checks every hour and installs a new build by itself (Doorstop restarts, or waits for a running session to end). The **Updates** section of the menu has **Check for Updates…**, **Update Automatically** (on by default; off means Sparkle asks first) and **Get Beta Builds** (every merged change instead of only stable releases).

`scripts/release.sh [notes]` publishes the committed code to the beta feed through the devonshire-labs release kit and tags the commit. Handoff runs it after every merge that changes the app.

## License

MIT. See [LICENSE](LICENSE).
