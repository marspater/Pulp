import AppKit
import Testing

struct MenuBarGlyphTests {
    @Test(arguments: [
        (20, false, 20, Flavor?.some(.grapefruit)), (21, false, 20, .lemon), (30, false, 20, .lemon), (31, false, 20, nil),
        (15, true, 20, .lime), (100, true, 20, .lime),
        (40, false, 40, .grapefruit), (50, false, 40, .lemon), (51, false, 40, nil),
        // With the warning off, low still starts at 10.
        (10, false, 0, .grapefruit), (20, false, 0, .lemon), (21, false, 0, nil),
    ])
    func colourFollowsTheLowRule(level: Int, isPluggedIn: Bool, threshold: Int, flavor: Flavor?) {
        #expect(MenuBarGlyph.flavor(level: level, isPluggedIn: isPluggedIn, lowThreshold: threshold) == flavor)
    }

    @Test func animationOnlyMovesWhenSomethingChanged() throws {
        let calm = MenuBarGlyph(level: 45, text: "1:20", isPluggedIn: false, lowThreshold: 20)
        var later = calm
        later.text = "1:19"
        #expect(MenuBarGlyph.Motion(from: calm.rest, was: calm.flavor, to: later) == nil)

        let plugged = MenuBarGlyph(level: 45, text: "45", isPluggedIn: true, lowThreshold: 20)
        let pour = try #require(MenuBarGlyph.Motion(from: calm.rest, was: calm.flavor, to: plugged))
        #expect(pour.kind == .pour && pour.duration <= 1)
        #expect(pour.frame(at: pour.duration) == nil)
        // The width never moves with the juice.
        #expect(plugged.image(pour.frame(at: 0.4)).size == plugged.image().size)
    }

    @Test func interruptedAnimationCarriesOnFromTheScreen() throws {
        let low = MenuBarGlyph(level: 20, text: "20", isPluggedIn: false, lowThreshold: 20)
        let alarm = try #require(MenuBarGlyph.Motion(
            from: MenuBarGlyph(level: 21, text: "21", isPluggedIn: false, lowThreshold: 20).rest, was: .lemon, to: low))
        let onScreen = try #require(alarm.frame(at: 0.3))
        let next = MenuBarGlyph(level: 19, text: "19", isPluggedIn: false, lowThreshold: 20)
        let glide = try #require(MenuBarGlyph.Motion(from: onScreen, was: low.flavor, to: next))
        #expect(glide.kind == .glide)
        #expect(glide.frame(at: 0) == onScreen)
    }

    @Test func unpluggingShrinksTheBoltBeforeItsSlotCloses() throws {
        let plugged = MenuBarGlyph(level: 45, text: "45", isPluggedIn: true, lowThreshold: 20)
        let unplugged = MenuBarGlyph(level: 45, text: "45", isPluggedIn: false, lowThreshold: 20)
        let glide = try #require(MenuBarGlyph.Motion(from: plugged.rest, was: plugged.flavor, to: unplugged))
        let midway = try #require(glide.frame(at: glide.duration / 2))
        #expect(midway.bolt > 0 && midway.bolt < 1)
        #expect(unplugged.image(midway).size == plugged.image().size)
        #expect(unplugged.image().size.width < plugged.image().size.width)
    }

    @Test func blinkingRedOnADarkMenuBarTurnsTheInkWhite() {
        let red = MenuBarGlyph.Paint(.grapefruit)
        NSAppearance(named: .darkAqua)?.performAsCurrentDrawingAppearance {
            #expect(red.ink(glow: 1) == .black)
            #expect(red.ink(glow: 0.15) == .white)
        }
    }

    /// Rendered into a bitmap of its own, at the height of the menu bar, where AppKit centres it.
    private struct Pixels {
        let width: Int, height: Int
        private var rgba: [UInt8]

        init(_ image: NSImage, scale: Int, appearance: NSAppearance.Name = .darkAqua, tint: NSColor? = nil) throws {
            width = Int(image.size.width) * scale
            height = 22 * scale
            rgba = [UInt8](repeating: 0, count: width * height * 4)
            let space = try #require(CGColorSpace(name: CGColorSpace.displayP3))
            let bitmap = CGContext(data: &rgba, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                   space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            let context = try #require(bitmap)
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
                let rect = NSRect(origin: NSPoint(x: 0, y: (22 - image.size.height) / 2), size: image.size)
                image.draw(in: rect)
                if let tint {
                    tint.setFill()
                    rect.fill(using: .sourceIn)
                }
            }
            NSGraphicsContext.restoreGraphicsState()
        }

        /// From the top left, 0 to 255.
        func callAsFunction(_ x: Int, _ y: Int, channel: Int = 3) -> Int { Int(rgba[(y * width + x) * 4 + channel]) }
    }

    private static let levels = [1, 27, 59, 99]

    @Test(arguments: [1, 2])
    func edgesSitOnPixelsAndCornersMatch(scale: Int) throws {
        // The empty part in colour is a single opaque layer, so its alpha is the shape's coverage.
        let glyph = MenuBarGlyph(level: 59, text: "59", isPluggedIn: false, lowThreshold: 20)
        let px = try Pixels(glyph.image(.init(fill: 0, paint: .init(.lime), bolt: 0)), scale: scale)
        let middle = px.height / 2
        let left = try #require((0..<px.width).first { px($0, middle) > 0 })
        let right = try #require((left..<px.width).first { px($0, middle) == 0 }) - 1
        let top = try #require((0..<px.height).first { px(left + 8 * scale, $0) > 0 })
        let bottom = try #require((0..<px.height).last { px(left + 8 * scale, $0) > 0 })
        #expect(top + bottom + 1 == px.height, "centred in the menu bar")
        let corner = 5 * scale
        for x in (left + corner)...(right - corner) { #expect(px(x, top) == 255 && px(x, bottom) == 255) }
        for y in (top + corner)...(bottom - corner) { #expect(px(left, y) == 255 && px(right, y) == 255) }
        for dy in 0..<corner { for dx in 0..<corner {
            let a = px(left + dx, top + dy)
            for b in [px(right - dx, top + dy), px(left + dx, bottom - dy), px(right - dx, bottom - dy)] { #expect(abs(a - b) <= 1) }
        } }
    }

    @Test(arguments: [1, 2])
    func restingJuiceEndsOnAPixel(scale: Int) throws {
        for level in [0, 100] + Self.levels {
            // Plain whatever the level, so alpha alone tells juice from empty.
            var glyph = MenuBarGlyph(level: level, text: nil, isPluggedIn: false, lowThreshold: 20)
            glyph.flavor = nil
            let px = try Pixels(glyph.image(), scale: scale)
            let row = (0..<px.width).map { px($0, px.height / 2) }
            let left = row.firstIndex { $0 > 0 } ?? 0, right = row[left...].firstIndex(of: 0).map { $0 - 1 } ?? 0
            let empty = 89   // the template's 35%
            #expect(row[(left + 5 * scale)...(right - 5 * scale)].allSatisfy { $0 == 255 || $0 == empty },
                    "level \(level) has a soft column")
            let full = row.filter { $0 == 255 }.count, body = 25 * scale
            #expect(level == 0 ? full == 0 : level == 100 ? full == body : full > 0 && full < body, "level \(level)")
        }
    }

    @Test(arguments: [1, 2])
    func swappingToTheTemplateIsInvisible(scale: Int) throws {
        let plain = MenuBarGlyph(level: 59, text: "59", isPluggedIn: false, lowThreshold: 20)
        let glide = try #require(MenuBarGlyph.Motion(from: .init(fill: 0.59, paint: .init(.lemon), bolt: 0), was: .lemon, to: plain))
        let last = try #require(glide.frame(at: glide.duration - 0.01))
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            var tint = NSColor.black
            NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance { tint = MenuBarGlyph.Paint.plain.resolved() }
            let rest = try Pixels(plain.image(), scale: scale, appearance: appearance, tint: tint)
            let frame = try Pixels(plain.image(last), scale: scale, appearance: appearance)
            let difference = (0..<rest.height).flatMap { y in (0..<rest.width).flatMap { x in
                (0..<4).map { abs(rest(x, y, channel: $0) - frame(x, y, channel: $0)) }
            } }.max()
            #expect(difference ?? 255 <= 2, "\(appearance.rawValue)")
        }
    }
}
