import AppKit
import SwiftUI

/// The menu bar battery. Drawn as vectors on demand, so it is sharp at any scale and costs nothing between changes.
struct MenuBarGlyph: Equatable {
    var level: Int
    var text: String?
    var isPluggedIn: Bool
    /// Nil is the monochrome template that the menu bar tints itself.
    var flavor: Flavor?

    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .bold)
    private static let bolt = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 7.5, weight: .bold))

    init(level: Int, text: String?, isPluggedIn: Bool, lowThreshold: Int) {
        self.level = level
        self.text = text
        self.isPluggedIn = isPluggedIn
        flavor = Self.flavor(level: level, isPluggedIn: isPluggedIn, lowThreshold: lowThreshold)
    }

    /// Green on power, red when low, yellow for the ten points before red, and plain otherwise.
    static func flavor(level: Int, isPluggedIn: Bool, lowThreshold: Int) -> Flavor? {
        if isPluggedIn { .lime }
        else if Flavor(deviceLevel: level, lowThreshold: lowThreshold) == .grapefruit { .grapefruit }
        // A warning about the warning.
        else if Flavor(deviceLevel: level - 10, lowThreshold: lowThreshold) == .grapefruit { .lemon }
        else { nil }
    }

    /// The glyph when nothing moves.
    var rest: Frame { Frame(fill: Double(level) / 100, paint: Paint(flavor), bolt: isPluggedIn ? 1 : 0) }

    /// The width holds still while the juice moves. An outgoing bolt keeps its slot until the move is over,
    /// so unplugging narrows the glyph once, at the end.
    func image(_ frame: Frame? = nil) -> NSImage {
        let frame = frame ?? rest
        let isTemplate = frame.paint == .plain
        // The template is drawn in black and tinted by the menu bar. Same drawing, so the swap at either end of a move
        // is invisible.
        let paint = isTemplate ? Paint(light: [0, 0, 0, 1], dark: [0, 0, 0, 1], solid: 0) : frame.paint
        let textWidth = text.map { NSAttributedString(string: $0, attributes: [.font: Self.font]).size().width } ?? 0
        let bolt = isPluggedIn || frame.bolt > 0 ? Self.bolt : nil
        let boltWidth = bolt?.size.width ?? 0
        let font = Self.font
        let contentWidth = textWidth + boltWidth
        // Whole points everywhere, so every edge lands on a pixel at 1x as well as at 2x.
        let glyph = BrandTheme.Size.Glyph.self
        let body = NSRect(x: glyph.gap, y: glyph.margin, width: max(glyph.body.width, contentWidth + BrandTheme.Space.xs).rounded(),
                          height: glyph.body.height)

        let canvas = NSSize(width: body.maxX + glyph.gap + glyph.nub.width, height: body.maxY + glyph.margin)
        let image = NSImage(size: canvas, flipped: false) { _ in
            // Runs again for every appearance the menu bar takes on, so the colours follow it. And for every scale:
            // whatever moves is rounded to that scale's pixels.
            let pixel = 1 / max(NSGraphicsContext.current?.cgContext.userSpaceToDeviceSpaceTransform.a ?? 2, 1)
            func snap(_ v: CGFloat) -> CGFloat { (v / pixel).rounded() * pixel }
            let shape = NSBezierPath(roundedRect: body, xRadius: BrandTheme.Radius.glyph, yRadius: BrandTheme.Radius.glyph)
            // 1 to 99 always shows some of both.
            let juice = frame.fill <= 0 || frame.fill >= 1 ? body.width * min(max(frame.fill, 0), 1)
                : min(max(snap(body.width * frame.fill), pixel), body.width - pixel)
            // Overdrawn past the body, so the clip alone makes the edge and corners aren't antialiased twice.
            let filled = NSRect(x: body.minX - 1, y: body.minY - 1, width: juice + 1, height: body.height + 2)
            let rest = NSRect(x: filled.maxX, y: filled.minY, width: body.width - juice + 2, height: filled.height)

            // Fill and empty part side by side, not one over the other, which would leave a fringe in the corners.
            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            paint.empty.resolved().setFill()
            NSRect(x: body.minX + (juice / pixel).rounded(.down) * pixel, y: rest.minY, width: rest.width, height: rest.height).fill()
            paint.empty.mixed(with: paint, by: frame.glow).resolved().setFill()
            filled.fill()
            NSGraphicsContext.restoreGraphicsState()
            paint.empty.resolved().setFill()
            let nub = NSRect(origin: NSPoint(x: body.maxX + glyph.gap, y: body.midY - glyph.nub.height / 2), size: glyph.nub)
            NSBezierPath(roundedRect: nub, xRadius: glyph.nub.width / 2, yRadius: glyph.nub.width / 2)
                .fill()

            let baseline = snap(body.midY - font.capHeight / 2)
            func content(_ ink: NSColor, operation: NSCompositingOperation = .sourceOver) {
                let x = snap(body.midX - contentWidth / 2)
                if let text {
                    NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: ink])
                        .draw(with: NSRect(x: x, y: baseline, width: textWidth + 1, height: 0))
                }
                if let bolt = bolt?.withSymbolConfiguration(.init(paletteColors: [ink])), frame.bolt > 0 {
                    let size = NSSize(width: bolt.size.width * frame.bolt, height: bolt.size.height * frame.bolt)
                    // The symbol's alignment rectangle is its cap height, so its middle lines up with the digits'.
                    let y = baseline + font.capHeight / 2 - bolt.alignmentRect.midY * frame.bolt
                    bolt.draw(in: NSRect(x: snap(x + textWidth + (boltWidth - size.width) / 2), y: snap(y),
                                         width: size.width, height: size.height),
                              from: .zero, operation: operation, fraction: 1)
                }
            }
            // Punched out as far as the paint is plain, so the menu bar's own tint reads through. Solid as far as
            // it's coloured: a hole would show the menu bar through yellow, which nobody can read.
            if paint.solid < 1 {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                content(.black.withAlphaComponent(1 - paint.solid), operation: .destinationOut)
                NSGraphicsContext.restoreGraphicsState()
            }
            if paint.solid > 0 {
                func solid(_ ink: NSColor) -> NSColor { ink.withAlphaComponent(ink.alphaComponent * paint.solid) }
                // Cut at the edge of the juice. The bolt is taller than the room inside.
                shape.addClip()
                NSGraphicsContext.saveGraphicsState()
                filled.clip()
                content(solid(paint.ink(glow: frame.glow)))
                NSGraphicsContext.restoreGraphicsState()
                rest.clip()
                content(solid(Paint.plain.resolved()))
            }
            return true
        }
        image.isTemplate = isTemplate
        return image
    }
}

extension MenuBarGlyph {
    /// What is on screen at one moment.
    nonisolated struct Frame: Equatable {
        /// Of the whole body, 0 to 1.
        var fill: Double
        var paint: Paint
        /// Scale of the bolt in its slot.
        var bolt: Double
        /// Opacity of the fill, for blinking.
        var glow = 1.0
    }

    /// A colour for a light and for a dark menu bar, kept as numbers so that two can be mixed mid-animation.
    nonisolated struct Paint: Equatable {
        var light: SIMD4<Double>
        var dark: SIMD4<Double>
        /// 0 is the template's look: a see-through empty part and a punched-out number. 1 is coloured: both solid.
        var solid: Double

        /// What a template looks like once the menu bar has tinted it, measured against the real thing: the vibrant
        /// label colour on a dark menu bar, the plain one on a light menu bar, where vibrancy darkens the vibrant one.
        static let plain: Paint = {
            func label(_ name: NSAppearance.Name) -> SIMD4<Double> {
                var color = NSColor.black
                NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
                    color = NSColor.labelColor.usingColorSpace(.displayP3) ?? .black
                }
                return [color.redComponent, color.greenComponent, color.blueComponent, color.alphaComponent]
            }
            return Paint(light: label(.aqua), dark: label(.vibrantDark), solid: 0)
        }()
        /// The menu bar's own white or black, that the empty part of a coloured battery mixes in. The backing with
        /// Reduce Transparency, which is the only time it admits to being solid.
        static let backdrop: Paint = {
            func backing(_ scheme: ColorScheme) -> SIMD4<Double> {
                var environment = EnvironmentValues()
                environment.colorScheme = scheme
                environment.forcedAccommodations = Accommodations(reducesTransparency: true)
                return numbers(ColorToken.backing.resolve(in: environment))
            }
            return Paint(light: backing(.light), dark: backing(.dark))
        }()

        init(light: SIMD4<Double>, dark: SIMD4<Double>, solid: Double = 1) {
            self.light = light
            self.dark = dark
            self.solid = solid
        }

        /// The deeper rind on a light menu bar, where the flesh would fade into it.
        init(_ flavor: Flavor?) {
            guard let flavor else { self = .plain; return }
            self.init(light: Self.numbers(flavor.rind), dark: Self.numbers(flavor.flesh))
        }

        private static func numbers(_ color: Color) -> SIMD4<Double> {
            let color = NSColor(color).usingColorSpace(.displayP3) ?? .black
            return [color.redComponent, color.greenComponent, color.blueComponent, color.alphaComponent]
        }

        /// The empty part. In colour it is opaque, so the wallpaper behind the menu bar can't take the number's
        /// contrast. Plain, it is the template's 35%.
        var empty: Paint {
            let hollow = Paint(light: light * [1, 1, 1, 0.35], dark: dark * [1, 1, 1, 0.35], solid: solid)
            return hollow.mixed(with: mixed(with: .backdrop, by: 0.65), by: solid)
        }

        func mixed(with other: Paint, by amount: Double) -> Paint {
            Paint(light: light + (other.light - light) * amount, dark: dark + (other.dark - dark) * amount,
                  solid: solid + (other.solid - solid) * amount)
        }

        /// For the appearance that is drawing right now.
        func resolved() -> NSColor {
            let c = NSAppearance.currentDrawing().bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(displayP3Red: c.x, green: c.y, blue: c.z, alpha: c.w)
        }

        /// Ink for the fill as it shows. Mid-blink that is mostly the empty part behind it, dark on a dark menu bar.
        func ink(glow: Double) -> NSColor { Self.ink(on: mixed(with: empty, by: 1 - glow).resolved()) }

        /// Black or white, whichever has more contrast with the fill.
        static func ink(on fill: NSColor) -> NSColor {
            let c = fill.usingColorSpace(.displayP3) ?? fill
            func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            let luminance = 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent)
                + 0.0722 * linear(c.blueComponent)
            // Where black and white have the same contrast: (L + 0.05)² = 0.05 × 1.05.
            return luminance > 0.179 ? .black : .white
        }
    }

    /// One animation from what is drawn now to a new glyph. Each new state has its own entrance, under a second.
    struct Motion {
        enum Kind { case pour, wash, alarm, glide }

        let kind: Kind
        let from: Frame
        let to: MenuBarGlyph

        /// Nil when nothing would move, such as a new minute in the time.
        init?(from: Frame, was flavor: Flavor?, to glyph: MenuBarGlyph) {
            guard from != glyph.rest else { return nil }
            kind = switch glyph.flavor == flavor ? nil : glyph.flavor {
            case .lime: .pour
            case .lemon: .wash
            case .grapefruit: .alarm
            default: .glide
            }
            self.from = from
            to = glyph
        }

        var duration: Double {
            switch kind {
            case .pour: 0.9
            case .wash: 0.7
            case .alarm: 0.85
            case .glide: 0.45
            }
        }

        /// Nil once it is over. At zero it is exactly `from`, so an interrupted animation carries on from there.
        func frame(at time: Double) -> Frame? {
            guard time < duration else { return nil }
            let p = max(time / duration, 0), end = to.rest
            func mix(_ a: Double, _ b: Double, _ amount: Double) -> Double { a + (b - a) * amount }
            func ease(_ x: Double) -> Double { 1 - pow(1 - min(max(x, 0), 1), 3) }
            // Out of the slot, a bit past where it should stop, and back.
            func pop(_ x: Double, by s: Double) -> Double {
                let x = min(max(x, 0), 1) - 1
                return 1 + (s + 1) * x * x * x + s * x * x
            }
            var frame = Frame(fill: mix(from.fill, end.fill, ease(p)), paint: from.paint.mixed(with: end.paint, by: ease(p)),
                              bolt: mix(from.bolt, end.bolt, ease(p)), glow: mix(from.glow, 1, ease(p)))
            switch kind {
            case .glide: break
            case .pour:
                // Drains in a blink, then the juice pours up from empty while it turns green.
                frame.fill = p < 0.15 ? mix(from.fill, 0, ease(p / 0.15)) : end.fill * pop((p - 0.15) / 0.85, by: 0.6)
                frame.paint = from.paint.mixed(with: end.paint, by: ease(p / 0.5))
                frame.bolt = mix(from.bolt, end.bolt * pop((p - 0.3) / 0.4, by: 1.2), ease(p / 0.3))
            case .wash:
                frame.fill = max(frame.fill - 0.07 * sin(.pi * p), 0)
            case .alarm:
                // Changes colour first, then blinks twice. Nobody misses that one.
                frame.paint = from.paint.mixed(with: end.paint, by: ease(p / 0.25))
                frame.fill = mix(from.fill, end.fill, ease(p / 0.3))
                let blink = sin(2 * .pi * max((p - 0.2) / 0.8, 0))
                frame.glow = mix(from.glow, 1, ease(p / 0.2)) * (1 - 0.85 * blink * blink)
            }
            return frame
        }
    }

    /// Puts the glyph on a button: one short animation per change, driven by the button's own display link,
    /// which is thrown away when it is done. Between changes nothing runs.
    final class Player: NSObject {
        private weak var button: NSButton?
        private var shown: MenuBarGlyph?
        private var drawn: Frame?
        private var motion: Motion?
        private var started: CFTimeInterval?
        private var link: CADisplayLink?

        /// Jumps instead at launch, while hidden, without a display and with Reduce Motion.
        func show(_ glyph: MenuBarGlyph?, on button: NSButton, animated: Bool) {
            // A new wattage changes the snapshot, not the glyph. It shouldn't cut an animation short.
            guard glyph != shown || button.image == nil else { return }
            self.button = button
            link?.invalidate()
            link = nil
            defer { shown = glyph }
            guard let glyph else {
                drawn = nil
                button.image = NSImage(systemSymbolName: "powerplug.fill", accessibilityDescription: nil)
                return
            }
            // A display link never fires for a view that nobody can see, and the old level would stay until somebody can.
            if animated, !MotionTokens.isReduced, button.window?.occlusionState.contains(.visible) == true,
               let shown, let drawn, let motion = Motion(from: drawn, was: shown.flavor, to: glyph) {
                self.motion = motion
                started = nil
                let link = button.displayLink(target: self, selector: #selector(step))
                link.add(to: .main, forMode: .common)
                self.link = link
            } else {
                motion = nil
                drawn = glyph.rest
                button.image = glyph.image()
            }
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let motion else { return link.invalidate() }
            let started = started ?? link.timestamp
            self.started = started
            if let frame = motion.frame(at: link.timestamp - started) {
                drawn = frame
                button?.image = motion.to.image(frame)
            } else {
                link.invalidate()
                self.link = nil
                self.motion = nil
                drawn = motion.to.rest
                button?.image = motion.to.image()
            }
        }
    }
}
