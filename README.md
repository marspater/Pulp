# Pulp

A battery companion for the Mac menu bar, made of fruit and Liquid Glass.

Your battery is a citrus slice with ten segments. It is a **tangerine** on battery, a **lime** on the charger, a **lemon** in Low Power Mode and a **grapefruit** when it is time to find a cable.

## What it does

- **Pop-up** when you plug in, unplug, run low, reach your charge limit, get full or get too hot. Pick one of five positions, or turn it off.
- **Panel** behind the menu bar icon: level, time remaining, maximum capacity, cycle count, charger wattage, and the power going into the battery and into the Mac.
- **Bluetooth devices** with their own levels and low battery alerts. Off until you turn it on, because macOS then asks for Bluetooth access.
- **Menu bar icon** showing percentage, time, cycle count, nothing, or hidden.
- **Notifications** that go quietly to Notification Center, or appear as banners when the pop-up is off.
- **A voice of its own.** Your battery is "Running on Pulp", its cycles are "Squeezes", and the low battery warning has fifteen jokes that take turns. Turn on **Keep It Serious** in Settings for the words macOS would use.
- **Launch at login**, sound effects, Reduce Motion, and translations (partly) in 16 languages.

Pulp makes no network requests and has no analytics, no updater and no dependencies.

## Requirements

- macOS 27.3 on a Mac with Apple silicon
- Xcode 27.3 with Swift 6.4 or later, to build it, and its Metal toolchain: `xcodebuild -downloadComponent MetalToolchain`

## Build

```bash
git clone https://github.com/marspater/Pulp.git
cd Pulp
xcodebuild -project Pulp.xcodeproj -scheme Pulp -configuration Release -derivedDataPath build build
open build/Build/Products/Release
```

Then drag `Pulp.app` to Applications. The build is signed to run locally and is not notarized.

```bash
xcodebuild -project Pulp.xcodeproj -scheme Pulp -derivedDataPath build test
```

To see the battery events without touching a cable, run a debug build with `-demo events` or `-demo panel`.

## How it works

| Folder | Contents |
|---|---|
| `Core` | `AppModel`, settings, the words, the alert rules, immutable readings with the parsers that make them, and the two monitors that talk to the hardware. No interface, so the tests run without launching the app. |
| `Pulp` | The app delegate, notifications and the demo. |
| `Pulp/Windows` | The status item, its panel and the pop-up. |
| `Pulp/Views` | What is inside those windows. |
| `DesignSystem` | Tokens (`BrandTheme`, `ColorToken`, `Flavor`, `MotionTokens`), components, the Metal shader that draws the fruit, the font for numbers, and a gallery of them. The rules are in [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md). |

- **Readings are pushed.** macOS tells Pulp when the power source changes. Only an open panel refreshes on a schedule, every 3 seconds, and connected Bluetooth devices are read about every 10 minutes.
- **Closed windows have no content.** The views are removed, not hidden, so nothing can animate in the background or while the display sleeps.
- **Strict concurrency.** Swift 6 mode with complete checking. The interface lives on the main actor, hardware reads in an actor, and only `Sendable` values cross between them.
- **No App Sandbox.** Battery details come from the I/O Registry and `system_profiler`, which the sandbox blocks. Release builds use the Hardened Runtime with no exceptions.

Some Bluetooth devices don't report a battery level to macOS at all. Pulp then lists them without one.

## Credits

Pulp is a fork of [BatteryBoi](https://github.com/thebarbican19/BatteryBoi) by Joe Barbour. The idea, the pop-up and many of the translations are theirs; the code was rewritten for macOS 27. See [NOTICE](NOTICE) and [MIGRATION_AUDIT.md](MIGRATION_AUDIT.md).

Numbers are set in [Monaspace Neon](https://github.com/githubnext/monaspace) by GitHub, under the [SIL Open Font License](DesignSystem/Fonts/MonaspaceNeon-LICENSE.txt).

Licensed under the [GNU General Public License v3.0](LICENSE), like the original.
