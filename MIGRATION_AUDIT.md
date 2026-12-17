# Migration audit: BatteryBoi → Pulp

Audited commit: `a84bec2` (upstream `main`). Audit machine: Apple silicon MacBook (`Mac17,3`), macOS 27.3 (26C62), Xcode 27.3 (27C47), Swift 6.4.4.

## 1. License and attribution

| Item | License | Obligation |
|---|---|---|
| BatteryBoi © Joe Barbour / Ovatar Ltd | GPL-3.0 | Pulp stays GPL-3.0. `LICENSE` is kept verbatim. Changes and origin are stated in `NOTICE` and `README.md`. |
| `SMC.swift` (SMCKit © beltex) | MIT | Never called by the app. Deleted, so no notice is needed. |

## 2. Base branch

`main`, not `v3`. `v3` (last commit 2026-01-06, so upstream is quieter than "3 years dead" suggests) adds 21k lines: CloudKit sync, an iOS app, a CLI, an Objective-C privileged helper and device classification. That is the opposite of this project's goal.

## 3. Targets and build settings

| Setting | Upstream | Pulp |
|---|---|---|
| Targets | `BatteryBoi` (app), no tests | `Pulp` (app), `PulpTests` (host-less) |
| Project format | explicit file references | synchronized folders |
| `MACOSX_DEPLOYMENT_TARGET` | 11.0 / 12.0 | 27.3 |
| `SWIFT_VERSION` | 5.0 | 6 (see note) |
| Bundle ID | `com.ovatar.batteryapp` | `com.marspater.pulp` |
| Team | `QYKKXLKZD6` | none, ad-hoc signed |
| Hardened runtime | on | on |

Note: `SWIFT_VERSION` selects a *language mode*. The 6.4.4 compiler accepts only `4`, `4.2`, `5` and `6`; `6.4` is an error. Language mode 6 on the 6.4.4 toolchain is the highest there is.

`highnote.wav` and `lownote.wav` are build inputs in the project but were never committed, so a clean clone of `main` is missing two resources. Pulp uses built-in system sounds.

### Entitlements

| Upstream | Decision |
|---|---|
| `aps-environment`, iCloud container, CloudKit | Removed. Only fed a history database nothing reads. |
| `automation.apple-events` | Removed with the AppleScript admin prompt. |
| `personal-information.calendars` | Removed with the calendar feature. |

Pulp is **not sandboxed**: reading `AppleSmartBattery` from the I/O Registry and launching `system_profiler` are not dependable inside App Sandbox. It needs no entitlements beyond hardened runtime.

### Info.plist

Removed: `SUFeedURL`, `SUPublicEDKey`, `EN_API_KEY`, `EN_PROJECT_NAME`, `SD_SLACK_CHANNEL`, `NSCalendars*`, the `batteryboi://` URL scheme (registered, but its handler is empty). Kept, reworded: `NSBluetoothAlwaysUsageDescription`.

## 4. Dependencies

| Package | Used? | Replacement |
|---|---|---|
| Sparkle 2.4.2 | yes | Removed. No release feed exists for a personal build. |
| EnalogSwift (branch `main`) | yes | Removed. Telemetry. |
| DynamicColor 5.0.1 | 2 hex literals | `ColorToken` and `Flavor` |
| FluidGradient 1.0.0 | linked, never imported | Removed |
| KeyboardShortcuts 1.13.0 | linked, never imported | Removed |

Result: **zero third-party dependencies**.

## 5. Non-Swift files

No `.m`, `.mm`, `.h`, `.c` or bridging headers. Instead:

| File | What it does | Replacement |
|---|---|---|
| `BBIOREGList.py` | parses `ioreg` text for Magic accessories | I/O Registry from Swift |
| `BBProfilerList.py` | `system_profiler SPBluetoothDataType` | IOBluetooth and CoreBluetooth. The report is still the only source for AirPods levels, so it runs while headphones are connected |
| `BBProfileScript.py` | runs `sudo profiles show`; the first MDM profile is sent to Enalog and Slack | Removed |
| `Views/Window/BatteryBoi.app` | a compiled app with Sparkle binaries, committed by accident | Removed |
| `xcuserdata`, `.DS_Store` | personal editor state | Removed, now ignored |

## 6. Deprecated or harmful API use

| Upstream | Problem | Pulp |
|---|---|---|
| 1 s `Timer` driving everything | wakes the CPU every second, forever | `IOPSNotificationCreateRunLoopSource` |
| `pmset -g batt \| grep` every 6 s | process spawn for a value IOPS provides | `kIOPSTimeToEmptyKey` / `kIOPSTimeToFullChargeKey` |
| `pmset -g \| grep lowpowermode` every 60 s | same | `ProcessInfo.isLowPowerModeEnabled` + notification |
| `system_profiler SPPowerDataType` every 60 s | same | registry; official health read on demand, once a day |
| two `python3` runs every 15 s, on the main thread | blocks the UI | native readers |
| `pmset -g therm` | always ends by resetting to `.optimal`, so the overheating alert can never stay on; DEBUG only | `ProcessInfo.thermalState` |
| `ioreg -l \| grep MaxCapacity` | returns 100 (a percentage) on Apple silicon; used as mAh | `BatteryData` keys |
| `NSAppleScript` + admin rights for Low Power Mode | unreachable from the UI | Removed |
| `kIOMasterPortDefault` | deprecated | `kIOMainPortDefault` |
| `ObservableObject`, Combine, `environmentObject` | legacy | Observation, `AsyncStream` |
| one-parameter `onChange`, `.cornerRadius`, `interactiveSpring(blendDuration:)` | deprecated | current SwiftUI |
| keyframe engine built on `asyncAfter` | schedules `n` copies of every step | native springs, `keyframeAnimator` |
| `CGDisplayPixelsWide(CGMainDisplayID())` for layout | wrong on any second display | the screen that owns the status item |
| global mouse monitor added on every window move | leaks one monitor per move | one monitor, only while open |
| `percent == 25` style alerts | missed if the level skips a value; repeats when it hovers | crossing + hysteresis |
| `try!` in the Bluetooth decoder | crashes on a device without an address | optional parsing |

## 7. What real hardware reports on macOS 27.3

- Raw capacities are nested in `BatteryData`. The old top-level `AppleRawMaxCapacity`, `NominalChargeCapacity` and `DesignCapacity` are gone.
- Top-level `MaxCapacity` is always 100, and `Temperature` is absent. Temperature is therefore optional in the model.
- `TimeRemaining`, `AvgTimeToEmpty` and `AvgTimeToFull` use `65535` for "unknown".
- `PowerTelemetryData` provides `SystemLoad`, `SystemPowerIn` and `BatteryPower` in milliwatts.
- macOS shows 98% maximum capacity here. `NominalChargeCapacity / DesignCapacity` gives 96.7% and `AppleRawMaxCapacity / DesignCapacity` gives 94.0%. No registry key holds 98, so Pulp reads the official figure from `system_profiler` (on demand, cached for a day) and marks the registry figure as an estimate when it has to fall back.
- IOBluetooth's battery selectors are private and return `0` for "unknown". A third-party Bluetooth LE mouse reports 0 on all of them, so those devices are read through the standard Battery Service (`180F`).

## 8. Feature decisions

| Upstream feature | Decision |
|---|---|
| Event HUD (plug, unplug, full, low, device) | **Kept, the hero.** Rebuilt on Liquid Glass. |
| HUD screen position | Kept, as a setting |
| Menu bar styles: time, percent, cycles, empty, hidden | Kept |
| Low / charge-limit thresholds, charge to 80% | Kept |
| Connected devices with battery | Kept, now with connection-driven updates |
| Sound effects | Kept, system sounds |
| Launch at login | Kept, but **opt-in**. Upstream turned itself on. |
| Connect/disconnect a device by clicking it | Removed. Clicking only selects. |
| Calendar "not enough battery for this meeting" | Removed. Needs full calendar access for one alert. |
| Activity and wattage history (Core Data + CloudKit) | Removed. Written hourly, read by nothing. |
| Update checks, rating and donation links, telemetry | Removed |
| Forced light/dark theme | Removed. Follows the system. |

## 9. Hardcoded upstream references to remove

`BatteryBoi`, `thebarbican19`, `com.ovatar.*`, `iCloud.com.ovatar.batteryboi`, `batteryboi.ovatar.io`, `api.ovatar.io` (appcast), Product Hunt link, Enalog key, Slack channel ID, `FUNDING.yml`, README badges, and the `AlertDevice*`, `SettingsRateLabel` and `About*` strings in all 17 localizations.

The Enalog key and Slack channel ID are upstream's, already public in their history, and remain visible in this fork's inherited commits.
