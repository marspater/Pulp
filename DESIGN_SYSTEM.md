# Pulp design system

Pulp is a battery made of fruit, behind glass. It has three surfaces: the **panel** under the menu bar icon, the **pop-up** that reacts to events, and a native **Settings** window. Everything in the first two is built from `DesignSystem/`. Settings is built from standard SwiftUI controls.

The idea: the battery level is the light behind a slice of fruit. Charged cells glow, empty ones wait in the dark. Around it is one calm piece of glass with precise numbers.

`DesignSystemGallery` shows every component in every state. `DesignRulesTests` and `ContrastTests` enforce what this page says.

## Principles

1. **The fruit is the only decoration.** Colour means battery state, never mood.
2. **Glass carries, text reads.** If wallpaper can make a label hard to read, the label wins.
3. **Native first.** A custom component needs a reason that fits in one sentence.
4. **Nothing moves, or exists, while nobody can see it.** Closed windows have no content.

## Tokens

| Token | Values | Use |
|---|---|---|
| `BrandTheme.Space` | `xxs` 4, `xs` 8, `s` 12, `m` 16, `l` 24, `xl` 32 | `xxs` between rows, `xs` from the edge of the shell, `s` and `m` between things that belong together, `xl` around the panel for the shadow of the glass |
| `BrandTheme.Radius` | `shell` 28, `row` = `shell` − `xs` | Nested corners share a centre: inner radius = outer radius − padding |
| `BrandTheme.Size` | panel, pop-up, rows, rings, icon | Anything with a fixed size, so that windows and lists can calculate theirs |
| `Number` | `hero` 52, `level` 22, `value` 16, `row` 13 | Numbers on their own, in Monaspace Neon: `Text(level.percent, number: .hero)` |
| `BrandTheme.Typeface` | `headline`, `label`, `detail`, `caption`, `symbol`, `wordmark` | Words and units, in SF Pro. `wordmark` is SF Rounded and only for "Pulp" in About |
| `ColorToken` | `.textSecondary`, `.textError`, `.backing`, `.hoverFill`, `.rowSelection` | Each resolves for light, dark, Increase Contrast and Reduce Transparency. Primary text is `.primary` |
| `Flavor` | `tangerine`, `lime`, `lemon`, `grapefruit` | On battery, plugged in, Low Power Mode (in the menu bar: nearly low), low or too hot |
| `MotionTokens` | `arrive`, `leave`, `morph`, `pour`, `sweep`, `ripple`, `touch` | Each becomes a short fade with Reduce Motion. Words that replace other words use the `fadeThrough` transition |

Need a value that isn't here? Add it to the token file, not to the screen.

## Type

- Neon has no optical sizes, so every size in `Number` has its own tracking. It gets too dense below 13 points.
- Whole numbers only. A decimal point is as wide as a digit and tears the number apart.
- Units are words: SF Pro, next to the number, on the same baseline. `%` belongs to the number, and `Int.percent` knows where: "64%", "64 %" in German, "%64" in Turkish.
- No Thin or Light. Glass eats thin strokes.
- Monaspace Neon is bundled as a variable font, under the OFL. It isn't installed or registered, so no other app sees it.

## Glass

One window, one piece of glass. From back to front: `glassEffect` → `.backing` → juice (`Flavor.rind` at `Flavor.juice`) → content. `glassSurface(in:juice:)` is the only place that does this.

- The panel is one shell. Its sections are separated by `SectionDivider`, not by more glass, and its rows are plain fills. Never put glass on glass.
- The juice belongs to the fruit. In the panel it fades out below it.
- The panel's outline is `Shell`: the rounded rectangle plus a beak (`Size.beak`) that points up at the menu bar icon from the gap under the menu bar. One outline, so glass, juice and highlight run over it. No icon, or an icon too close to a corner, means no beak. The panel grows out of the beak when it opens.
- **Apps can't read the Liquid Glass slider** in System Settings. `.backing` exists because, at the clearest setting, white text over a white window drops to 2:1 without it. Don't lower it to get "more glass"; `ContrastTests` will fail.
- Don't use `Glass.tint`. It disappears when the window isn't key, and the pop-up never is.
- Increase Contrast and Reduce Transparency are separate from the slider. Read them through `\.accommodations`, so the gallery can force them.

## The fruit

`Citrus.metal` draws it, `CitrusRing` puts it on screen. It is computed, not a picture, so it is sharp at any size and costs nothing while nothing changes.

- **One flavour per surface.** The rows of the device list are small enough to be the exception.
- **Light changes the colour, once per event.** Power arrives from the centre. Everything else closes in from the peel. `SweepReader` does this whenever its flavour changes. Choosing another device is not such an event: its fruit fades in.
- **Plugging in goes further:** in the pop-up, the light leaves the fruit and crosses the glass. It may be bright along the rim, but behind text never more than `Flavor.crest`.
- **A low battery loses its light** until only the remaining cells glow.
- Nothing loops. Nothing moves without an event.
- Up to `Size.icon` the fruit is flat (`CitrusSegments`), because cells would only be noise.
- The layers of the app icon are rendered from the same shader. They are pictures and don't follow when the fruit changes.

## Menu bar

`MenuBarGlyph` draws the battery next to the clock, as vectors. `MenuBarGlyph.flavor(level:isPluggedIn:lowThreshold:)` is the one place that picks its colour:

| State | When | Looks |
|---|---|---|
| Green (`lime`) | Plugged in, at any level. Beats the other two | Bolt next to the number |
| Red (`grapefruit`) | On battery, at or below the low rule of `Flavor(deviceLevel:lowThreshold:)`: 20 by default, never below 10 | Blinks twice on the way in |
| Yellow (`lemon`) | On battery, the ten points above red: 21 to 30 by default | Number only, like plain, so the number carries it |
| Plain | Everything else. Low Power Mode doesn't change it | The system's template, tinted by the menu bar |

- Light menu bars get the `rind`, dark ones the `flesh`. The drawing runs again for each appearance.
- Plain punches the number out. Coloured states draw it solid instead: black or white over the fill, whichever has more contrast, and the menu bar's text colour over the empty part. A hole would show the menu bar through yellow.
- Colour is never the only sign: the number and the bolt stay.
- On the pixel grid at 1x and 2x: the body is 12 pt high in a 16 pt image, so it sits in the middle of the 22 pt menu bar on whole pixels, and its edges are whole points. At rest the juice ends on a device pixel (1 to 99 always shows some of both), the number's baseline and the bolt land on one too. `MenuBarGlyphTests` renders it to check.
- Next to plain, frames take on the template's look, a see-through empty part and a punched number, so the swap to the template at either end of a move is invisible.
- It moves once per change, under a second, then nothing runs: plugging in pours from empty and pops the bolt in, yellow washes in with a small dip, red blinks twice, anything else glides. The width never changes during a move. Unplugging narrows it once, after the bolt has shrunk away. An interrupted move carries on from what is on screen.
- No movement at launch, while the icon is hidden or with Reduce Motion.

## App icon

Three icons ship in the asset catalog, and General in Settings picks one. Split Slice (`AppIcon`) is the default, the one Finder and Spotlight show after a fresh install. Flat Wheel (`AppIconWheel`) and Fresh Orange (`AppIconPhoto`) are alternates.

- macOS has no API for alternate app icons. Pulp writes the chosen name into `CFBundleIconName` in its own Info.plist, signs itself again ad hoc (`codesign --preserve-metadata`, which keeps the hardened runtime) and touches the bundle. So all three follow the dark, clear and tinted icon styles. If signing fails, the old plist goes back.
- Signing again changes the app's identity for macOS, so after a switch it may ask for Bluetooth access again.
- It needs a writable app folder. Where there is none, the selection stays on what the app wears and says what to do.
- A rebuild or an update brings back the default. At launch Pulp puts the chosen one back, but only when the plist names another.

## Components

| Component | Use it for |
|---|---|
| `.glassShell(juice:beak:)` | The whole panel, its beak at an x on the top edge |
| `SectionDivider` | Between the sections of the shell |
| `.buttonStyle(.row)`, `.compactRow` | Everything clickable inside the shell |
| `.buttonStyle(.footer)` | Actions side by side at the end of the shell |
| `RowLabel`, `DeviceRow` | Symbol, name and a value on the right |
| `DisclosureRow` | More of the same section |
| `Metric` | A number with its unit, and its name below |
| `Notice` | One line when there is nothing to list |
| `CitrusRing` | A level. It is decorative for VoiceOver, so always show the number as text too |
| `SweepReader` | Anything with a fruit whose flavour can change while you look |
| `PopUpButtonStyle` | The pop-up, which is one single button |

### States

| State | How |
|---|---|
| Hover, pressed, disabled | `pointerFeedback(in:isPressed:)`, in every custom button style |
| Focused | The system's ring, shaped by `pointerFeedback` |
| Selected | `.rowSelection`, plus the `.isSelected` trait |
| Inactive window | Settings gets it from the system. The panel closes when it loses focus and the pop-up never has it, so `GlassPanel` keeps `appearsActive` on. Don't add inactive styles to panel components: they could never show |

### Not built yet

Pulp has no sidebar, toolbar, table, search field, text field, sheet or inspector. When a feature needs one, start with the system's: `NavigationSplitView`, `.toolbar`, `Table`, `.searchable`, `TextField`, `.sheet`, `.inspector`. Give toolbars and sidebars no background of their own. For corners that must follow a system container, use `ConcentricRectangle`.

## Words

Pulp has two voices, and both are in `Core/Voice.swift`. The groovy one is the default. **Keep It Serious** in Settings switches to the words macOS would use. The jokes are English only, so every other language always gets the plain, translated words. One exception: the low battery warning in Ukrainian, which has no serious switch to hide from.

- **Every joke stands on a fact.** The number, the time or the instruction stays. "Single Digits, Baby" has 8% next to it, and "Turning Into Marmalade" is followed by "Your Mac is too hot."
- **Every joke has a translation.** `.plainly(…)` gives the plain word to the pointer and to VoiceOver. The pop-up has no tooltip, only the label for VoiceOver.
- **Every joke fits on its line.** `VoiceTests` measures them in the real fonts. Too long? Make it shorter, not the font smaller.
- **No joke twice in a row.** Low battery warnings take turns, also after a restart.
- **Settings, permissions and errors don't joke.** That's where people are already annoyed.
- A new line always comes in both voices.

- Title Case for buttons, menus and labels. Sentence case, with a full stop, for messages.
- Say what happened or what to do: "Allow Bluetooth for Pulp in System Settings." Never "Something went wrong".
- `…` for an action that opens something else, or for work in progress. Never three dots.
- Buttons with only an icon need an accessibility label. Decorative images need `accessibilityHidden(true)`.

## Do and don't

| Do | Don't |
|---|---|
| `.foregroundStyle(.textSecondary)` | `.foregroundStyle(.primary.opacity(0.75))` |
| `.padding(BrandTheme.Space.xs)` | `.padding(10)` |
| `Button(action:) { … }.buttonStyle(.row)` | `.onTapGesture { … }` |
| `.glassShell(juice:)` | `.glassEffect()` in a screen |
| `Text(level.percent, number: .value)` | `Text("\(level)%").font(.custom("Monaspace Neon", size: 16))` |
| `withAnimation(MotionTokens.morph)` | `withAnimation(.spring)` |

## Checking a change

1. Add new components to `DesignSystemGallery` and look at all four previews.
2. Run the tests.
3. For anything that touches glass, type or text colour, measure the real windows. Previews can't show what is behind them:

   ```bash
   Tools/audit.sh
   ```

   It holds each look over white, black and colourful backgrounds, captures it, finds all text and fails below 4.5:1. `Tools/audit.sh 1` does the same with the Liquid Glass slider at fully tinted. A notification or another window in front of a capture also fails it, so look at `build/audit` before changing anything.
