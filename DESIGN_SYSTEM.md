# Pulp design system

Pulp is a battery made of fruit, behind glass. It has three surfaces: the **panel** under the menu bar icon, the **pop-up** that reacts to events, and a native **Settings** window. Everything in the first two is built from `DesignSystem/`. Settings is built from standard SwiftUI controls.

`DesignSystemGallery` shows every component in every state. `DesignRulesTests` and `ContrastTests` enforce what this page says.

## Principles

1. **The fruit is the only decoration.** Colour means battery state, never mood.
2. **Glass carries, text reads.** If wallpaper can make a label hard to read, the label wins.
3. **Native first.** A custom component needs a reason that fits in one sentence.
4. **Nothing moves, or exists, while nobody can see it.** Closed windows have no content.

## Tokens

| Token | Values | Use |
|---|---|---|
| `BrandTheme.Space` | `xxs` 4, `xs` 8, `s` 12, `m` 16, `l` 24, `xl` 32 | `xxs` between rows, `xs` inside cards, `s` between cards, `xl` around the panel for the shadow of the glass |
| `BrandTheme.Radius` | `card` 24, `row` = `card` − `xs` | Nested corners share a centre: inner radius = outer radius − padding |
| `BrandTheme.Size` | panel, pop-up, rows, rings, icon | Anything with a fixed size, so that windows and lists can calculate theirs |
| `BrandTheme.Typeface` | `hero`, `level`, `title`, `value`, `caption`, `symbol` | SF Rounded. Add `monospacedDigit()` to every number that can change |
| `ColorToken` | `.textSecondary`, `.textError`, `.backing`, `.hoverFill`, `.rowSelection` | Each resolves for light, dark, Increase Contrast and Reduce Transparency. Primary text is `.primary` |
| `Flavor` | `tangerine`, `lime`, `lemon`, `strawberry` | On battery, plugged in, Low Power Mode, low or too hot |
| `MotionTokens` | `arrive`, `leave`, `morph`, `pour`, `touch` | Each becomes a short fade with Reduce Motion |

Need a value that isn't here? Add it to the token file, not to the screen.

## Glass

One card, from back to front: `glassEffect` → `.backing` → juice (`Flavor.rind` at `Flavor.juice`) → content. `glassSurface(in:juice:)` is the only place that does this.

- Cards sit side by side in one `GlassEffectContainer`. Never put glass on glass. Rows inside a card are plain fills.
- **Apps can't read the Liquid Glass slider** in System Settings. `.backing` exists because, at the clearest setting, white text over a white window drops to 2:1 without it. Don't lower it to get "more glass"; `ContrastTests` will fail.
- Don't use `Glass.tint`. It disappears when the window isn't key, and the pop-up never is.
- Increase Contrast and Reduce Transparency are separate from the slider. Read them through `\.accommodations`, so the gallery can force them.

## Components

| Component | Use it for |
|---|---|
| `.glassCard(_:in:juice:)` | A card in the panel. Juice only on the card that shows the battery |
| `.buttonStyle(.glassCapsule)` | Actions that float next to the cards |
| `.buttonStyle(.row)`, `.compactRow` | Everything clickable inside a card |
| `RowLabel`, `DeviceRow` | Symbol, name and a value on the right |
| `DisclosureRow` | More of the same card |
| `Metric` | A number with its name |
| `Notice` | One line when there is nothing to list |
| `CitrusRing` | A level. It is decorative for VoiceOver, so always show the number as text too |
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
| `.glassCard("hero", in: glass)` | `.glassEffect()` in a screen |
| `withAnimation(MotionTokens.morph)` | `withAnimation(.spring)` |

## Checking a change

1. Add new components to `DesignSystemGallery` and look at all four previews.
2. Run the tests.
3. For anything that touches glass or text colour, look at the real panel. Previews can't show what is behind a window:

   ```bash
   Pulp.app/Contents/MacOS/Pulp -demo audit -showsDevices YES -NSGlassTintAmount 0
   ```

   It holds each look over white, black and colourful backgrounds and prints where it is on screen. `-NSGlassTintAmount` overrides the slider for this run only: 0 is clearest, 1 is fully tinted.
