<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/header-dark.png">
  <img src=".github/images/header-light.png" alt="Pulp: the panel with a battery at 64% as a slice of citrus, next to three pop-ups for plugging in, a low battery and a full one">
</picture>

**A battery companion for the Mac menu bar, made of fruit and Liquid Glass.**

![macOS 27.3](https://img.shields.io/badge/macOS-27.3-ff7a00?logo=apple&logoColor=white)
![Apple silicon only](https://img.shields.io/badge/Apple_silicon-only-3fae2a)
![Swift 6](https://img.shields.io/badge/Swift-6-f2b600?logo=swift&logoColor=white)
![No dependencies](https://img.shields.io/badge/dependencies-none-e8245c)
[![GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-7a3b1d)](LICENSE)

</div>

## Pick your fruit

Your battery is a citrus slice with ten segments, and the light behind it is your charge. The fruit tells you the rest:

<div align="center">

<table>
<thead>
<tr>
<th align="center" width="25%"><img src=".github/images/tangerine.png" width="64" alt=""></th>
<th align="center" width="25%"><img src=".github/images/lime.png" width="64" alt=""></th>
<th align="center" width="25%"><img src=".github/images/lemon.png" width="64" alt=""></th>
<th align="center" width="25%"><img src=".github/images/grapefruit.png" width="64" alt=""></th>
</tr>
</thead>
<tbody>
<tr>
<td align="center"><b>Tangerine</b></td>
<td align="center"><b>Lime</b></td>
<td align="center"><b>Lemon</b></td>
<td align="center"><b>Grapefruit</b></td>
</tr>
<tr>
<td align="center">On battery</td>
<td align="center">Plugged in</td>
<td align="center">Low Power Mode</td>
<td align="center">Low, or too hot</td>
</tr>
</tbody>
</table>

</div>

## What it does

| Part | What you get |
|---|---|
| **Pop-up** | Appears when you plug in, unplug, run low, reach your charge limit, get full or get too hot. Five positions, or none. |
| **Panel** | Level, time left, maximum capacity, cycle count, charger wattage, and the power going into the battery and into the Mac. |
| **Bluetooth devices** | Their own levels and low battery alerts. Off until you turn it on, because macOS then asks for Bluetooth access. |
| **Menu bar icon** | With percentage, time, cycle count or nothing next to it. Or no icon at all. |
| **Notifications** | Go quietly to Notification Center, or appear as banners when the pop-up is off. |
| **Languages** | English and Ukrainian in full, 15 more in part. |
| **Launch at Login** | If you want. Pulp doesn't invite itself. |

**It also talks.** Your battery is "Running Free", its cycles are "Squeezes", and the low battery warning has fifteen jokes that take turns. Not in the mood? **Keep It Serious** in Settings brings back the words macOS would use.

**It keeps to itself.** No network requests, no analytics, no updater.

## Build it

You need a Mac with Apple silicon, macOS 27.3 and Xcode 27.3.

```bash
xcodebuild -downloadComponent MetalToolchain   # once, for the fruit
git clone https://github.com/marspater/Pulp.git && cd Pulp
xcodebuild -project Pulp.xcodeproj -scheme Pulp -configuration Release -derivedDataPath build build
open build/Build/Products/Release
```

Then drag `Pulp.app` to Applications. It is signed to run locally and not notarized.

<details>
<summary><b>Tests and demo</b></summary>

<br>

```bash
xcodebuild -project Pulp.xcodeproj -scheme Pulp -derivedDataPath build test
```

To see the battery events without touching a cable, run a debug build with `-demo events` or `-demo panel`. `Tools/audit.sh` photographs the panel and the pop-up in 90 looks and measures the contrast of their text.

</details>

## Under the peel

| Folder | Contents |
|---|---|
| `Core` | The model, settings, words, alert rules, parsers and the two monitors that talk to the hardware. No interface, so the tests run without launching the app. |
| `Pulp` | The app itself: windows, views, notifications and the demo. |
| `DesignSystem` | Colours, type, motion, components and the Metal shader that draws the fruit. The rules are in [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md). |
| `Tools` | The contrast audit, and the coverage report for SonarQube. |

- **It sleeps when you don't look.** macOS tells Pulp when the battery changes. Only an open panel refreshes on a schedule, every 3 seconds, and connected Bluetooth devices are read about every 10 minutes.
- **Closed windows are empty.** The views are removed, not hidden, so nothing can animate in the background.
- **Strict concurrency.** Swift 6 mode with complete checking. The interface lives on the main actor, hardware reads in an actor.
- **No App Sandbox.** Battery details come from the I/O Registry and `system_profiler`, which the sandbox blocks. Release builds use the Hardened Runtime with no exceptions.

Some Bluetooth devices never tell macOS their battery level. Pulp lists them without one.

## License

[GPL-3.0](LICENSE). Credits are in [NOTICE](NOTICE).
