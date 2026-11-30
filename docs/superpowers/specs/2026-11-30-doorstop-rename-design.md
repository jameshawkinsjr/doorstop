# Rename Pomodoro Timer to Doorstop (POMO-4)

## Why

The app keeps the Mac awake: timed sessions and rules (power, Wi-Fi, hours). It isn't a Pomodoro focus timer, and the name will mislead people once it's open source and on the Mac App Store.

## Goals

- Every user-visible "Pomodoro Timer" and the tomato become "Doorstop" and a door.
- Internal names follow, so the open-source code doesn't carry the old name.

Non-goals: App Store packaging, sandboxing and leaving the updater out of the store build (another session owns that). Renaming the local `pomodoro-timer` folder or the Handoff POMO key.

Anti-goal: losing the user's rules, or leaving the updater half-renamed so it can't find its own releases.

## Approaches

1. **Rename everything, new bundle id, one manual reinstall** (chosen). The only self-updating copy is on this Mac, so one hand install is cheap and the code ends up clean.
2. Keep `com.jameshawkins.PomodoroTimer` and the old releases folder so the update installs itself. Rejected: the open-source code would carry the old name forever, and the file on disk would stay "Pomodoro Timer.app" (the installer writes over the existing path).
3. A bridge release that teaches the old app the new folder and bundle id. Rejected: code for one install on one Mac.

## Decisions

| Thing | Before | After |
|---|---|---|
| Display name | Pomodoro Timer | Doorstop |
| Bundle id | com.jameshawkins.PomodoroTimer | com.jameshawkins.Doorstop |
| Executable, targets | PomodoroTimer, PomodoroTimerCore (+Tests) | Doorstop, DoorstopCore (+Tests) |
| Releases folder | ~/Library/Application Support/Pomodoro Timer/releases | ~/Library/Application Support/Doorstop/releases |
| Env override | POMODORO_RELEASES | DOORSTOP_RELEASES |
| Disk image | Pomodoro-Timer-<version>-<build>.dmg | Doorstop-<version>-<build>.dmg |
| Caches | ~/Library/Caches/Pomodoro Timer/Updates | ~/Library/Caches/Doorstop/Updates |
| Menu bar icon | drawn tomato (TomatoIcon.swift) | SF Symbols door: `door.left.hand.open` while holding awake, `door.left.hand.closed` when idle; template image |
| App icon | tomato | the open door, white, on a coloured rounded square, rendered by scripts/make_icon |

- VERSION stays 1.0.0; the build number keeps counting.
- README and CLAUDE.md change in the same commit; CLAUDE.md's bundle id rule names the new id.

## Migration on this Mac (manual, once)

Install Doorstop.app, quit Pomodoro Timer, then `defaults export com.jameshawkins.PomodoroTimer - | defaults import com.jameshawkins.Doorstop -`, turn Launch at Login on again, delete Pomodoro Timer.app.

## Left to the builder

The app icon's colour and proportions; checking the door symbols render on macOS 13.
