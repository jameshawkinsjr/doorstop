# Doorstop Rename Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rename Pomodoro Timer to Doorstop everywhere and replace the tomato with a door.

**Architecture:** A mechanical rename (directories, SwiftPM targets, Info.plist, scripts, strings), then a new `DoorIcon` that uses SF Symbols for the menu bar and feeds the existing `scripts/make_icon` renderer for the app icon.

**Tech Stack:** Swift 6, SwiftPM, AppKit, Swift Testing, bash.

**Spec:** `docs/superpowers/specs/2026-11-30-doorstop-rename-design.md`

## Global Constraints

- Display name `Doorstop`; bundle id `com.jameshawkins.Doorstop`; executable and targets `Doorstop`, `DoorstopCore`, `DoorstopTests`, `DoorstopCoreTests`.
- Releases folder `~/Library/Application Support/Doorstop/releases`, override `DOORSTOP_RELEASES`, images `Doorstop-<version>-<build>.dmg`, caches `~/Library/Caches/Doorstop/Updates`.
- Menu bar symbols `door.left.hand.open` (holding awake) and `door.left.hand.closed` (idle), template images. macOS 13 minimum stays.
- README.md and CLAUDE.md change in the same commit as the code they describe. `swift test` and `./build.sh` pass before each commit.
- Never run `scripts/release.sh` without a throwaway `DOORSTOP_RELEASES`.

## Review Focus

1. `release.sh` and `ReleaseFolder.defaultURL` naming different folders: the app would never see a release. Pinned by `releasesFolderIsNamedForDoorstop` (Task 1) plus the grep in Task 1 Step 4.
2. The update helper script dropping `DOORSTOP_RELEASES` when it reopens the app. Covered by the Task 1 grep (no `POMODORO_` left).
3. A door symbol missing at runtime: the status item would have no image and the app would be invisible. Pinned by `doorSymbolsExist` (Task 2).
4. Leftover "Pomodoro"/"tomato" in user-visible text (menu, tooltips, alerts, Location prompt). Task 1 Step 4 grep.
5. The user's rules not carrying over: covered by the manual `defaults export | defaults import` step, documented in CLAUDE.md (Task 1).

---

### Task 1: Rename names and paths

**Files:**
- Move: `Sources/PomodoroTimer` → `Sources/Doorstop`, `Sources/PomodoroTimerCore` → `Sources/DoorstopCore`, `Tests/PomodoroTimerTests` → `Tests/DoorstopTests`, `Tests/PomodoroTimerCoreTests` → `Tests/DoorstopCoreTests`
- Modify: `Package.swift`, `Resources/Info.plist`, `build.sh`, `make_dmg.sh`, `scripts/release.sh`, `scripts/make_icon.sh`, every Swift file naming the old app, `README.md`, `CLAUDE.md`
- Test: `Tests/DoorstopCoreTests/UpdateCheckerTests.swift`

**Interfaces:**
- Produces: modules `Doorstop`, `DoorstopCore`; `ReleaseFolder.defaultURL` = `DOORSTOP_RELEASES` else `…/Application Support/Doorstop/releases`.

- [ ] **Step 1: Write the failing test** in `UpdateCheckerTests.swift`

```swift
@Test func releasesFolderIsNamedForDoorstop() throws {
    try #require(ProcessInfo.processInfo.environment["DOORSTOP_RELEASES"] == nil)
    #expect(ReleaseFolder.defaultURL.path.hasSuffix("/Application Support/Doorstop/releases"))
}
```

- [ ] **Step 2: Run** `swift test --filter releasesFolderIsNamedForDoorstop`. Expected: FAIL (path ends in `Pomodoro Timer/releases`).
- [ ] **Step 3: Rename.** `git mv` the four directories; replace, in that order, `PomodoroTimerCore`→`DoorstopCore`, `PomodoroTimer`→`Doorstop`, `Pomodoro Timer`→`Doorstop`, `Pomodoro-Timer`→`Doorstop`, `POMODORO_RELEASES`→`DOORSTOP_RELEASES`, `pomodoro-`→`doorstop-` in all tracked files except `docs/superpowers/`. Location usage strings: "Doorstop uses Location permission only to read the Wi-Fi network name, for rules that name a network." README intro describes a keep-awake app, not a timer. CLAUDE.md gets one line: the app was Pomodoro Timer (`com.jameshawkins.PomodoroTimer`); old installs don't update across the rename; carry settings with `defaults export … | defaults import …`.
- [ ] **Step 4: Verify.** `swift test` all pass; `./build.sh` prints `Built build/Doorstop.app`; `git grep -n -i -E "pomodoro|POMODORO_" -- . ':!docs/superpowers'` shows only CLAUDE.md's history line.
- [ ] **Step 5: Commit** `POMO-4: Rename Pomodoro Timer to Doorstop`.

### Task 2: Door icon

**Files:**
- Replace: `Sources/Doorstop/TomatoIcon.swift` → `Sources/Doorstop/DoorIcon.swift`
- Modify: `Sources/Doorstop/AppDelegate.swift:26-27`, `scripts/make_icon.swift` (`drawIcon()`), `scripts/make_icon.sh`, `Resources/AppIcon.icns` (regenerated), README.md (icon wording)
- Test: `Tests/DoorstopTests/DoorIconTests.swift`

**Interfaces:**
- Produces: `enum DoorIcon { static func symbolName(active: Bool) -> String; static func menuBarImage(active: Bool) -> NSImage }`. `menuBarImage` is a template image with accessibility description "Doorstop: keeping the Mac awake" / "Doorstop: off".

- [ ] **Step 1: Write the failing test**

```swift
@Test func doorSymbolsExist() {
    for active in [true, false] {
        #expect(NSImage(systemSymbolName: DoorIcon.symbolName(active: active), accessibilityDescription: nil) != nil)
        #expect(DoorIcon.menuBarImage(active: active).isTemplate)
    }
}
```

- [ ] **Step 2: Run** `swift test --filter doorSymbolsExist`. Expected: compile failure, `DoorIcon` not found.
- [ ] **Step 3: Implement** `DoorIcon` in `DoorIcon.swift` and delete `TomatoIcon.swift`; AppDelegate uses `DoorIcon.menuBarImage`. `drawIcon()` keeps the tile and shadow, uses a warm amber gradient, and draws `DoorIcon.symbolName(active: true)` in white (palette colour) centred at about 520 pt. `make_icon.sh` compiles `DoorIcon.swift`. Run `scripts/make_icon.sh`.
- [ ] **Step 4: Verify.** `swift test` all pass; `./build.sh`; look at the 512 px PNG from the icon and at both menu bar images rendered to PNG.
- [ ] **Step 5: Commit** `POMO-4: Door icon for the menu bar and app`.
