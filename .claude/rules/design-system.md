---
paths:
  - "Pulp/Views/**"
  - "Pulp/Windows/**"
  - "DesignSystem/**"
---

# Design rules

Read `DESIGN_SYSTEM.md` before changing anything people can see. These rules are mandatory.

## Any button or control
- Use `.row`, `.compactRow` or `.footer` in the panel, and standard controls in Settings. Never `onTapGesture`.
- One flavour per window, and no second accent colour. Small fruit in device rows may differ. The gallery is exempt: it shows every flavour at once.
- A new button style uses `pointerFeedback(in:isPressed:)`, which brings hover, pressed, disabled and the focus shape.
- Don't add inactive-window styles to panel or pop-up components. They could never show.

## Any layout
- Distances from `BrandTheme.Space`, fixed sizes from `BrandTheme.Size`, corners from `BrandTheme.Radius`.
- Inner radius = outer radius − padding. Inside a system container, use `ConcentricRectangle`.
- If a window's content can grow, check that `BrandTheme.Size` still leaves room for it.
- Sidebars and toolbars: the system's, edge to edge, without custom backgrounds.

## Any glass or colour
- Only `glassSurface` and `glassShell` create glass. One piece per window, never glass on glass.
- The fruit moves only after an event, and only once. No loops.
- Never lower `.backing` or raise text transparency to make something prettier. `ContrastTests` must pass unchanged.
- Colour means battery state (`Flavor`). Everything else is `.primary` or a `ColorToken`.
- The accent colour is the system's. Never set one, neither in code nor in an asset catalog.

## Any new feature or screen
1. Compose it from `DesignSystem/` first.
2. Missing something? Use the system's component before writing one.
3. Still missing? Add it to `DesignSystem/` and to `DesignSystemGallery`, then use it.
4. Never put raw colours, sizes, radii, fonts or animations in a screen. `DesignRulesTests` fails on them. Extend the tokens instead of excluding a file.

## Any text
- Words about a battery go into `Core/Voice.swift`, in both voices. A joke needs `.plainly(…)` where it replaces a label, and must pass `VoiceTests`.
- Numbers on their own use `Text(_, number:)`, words and units `BrandTheme.Typeface`. Whole numbers only, nothing thin.
- Percentages come from `Int.percent`, never from a typed `%`. Not every language writes 64%.
- Title Case for controls, sentence case with a full stop for messages, `…` instead of three dots.
- Errors say what happened and what to do.
- Every icon-only button has an accessibility label, every decorative image is hidden from VoiceOver.

## Before you are done
- Build without warnings, run all tests, look at the gallery in all four previews.
- Changed glass, text colour or type? Run `Tools/audit.sh` and look at what it captured.
