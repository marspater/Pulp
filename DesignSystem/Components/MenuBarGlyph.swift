import AppKit

/// The menu bar battery. Drawn as vectors on demand, so it is sharp at any scale and costs nothing between changes.
struct MenuBarGlyph: Equatable {
    var level: Int
    var text: String?
    var isPluggedIn: Bool
    var isLow: Bool

    private static let height: CGFloat = 13
    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .bold)

    func image() -> NSImage {
        let text = text.map { NSAttributedString(string: $0, attributes: [.font: Self.font]) }
        let bolt = isPluggedIn ? NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 7.5, weight: .bold)) : nil
        let textWidth = text?.size().width ?? 0
        let boltWidth = bolt?.size.width ?? 0
        let contentWidth = textWidth + boltWidth
        let body = NSRect(x: 0.5, y: 2, width: max(25, contentWidth + 8).rounded(), height: Self.height)

        let image = NSImage(size: NSSize(width: body.maxX + 3.5, height: Self.height + 4), flipped: false) { _ in
            let color: NSColor = isLow ? .systemRed : .black
            let shape = NSBezierPath(roundedRect: body, xRadius: 4.2, yRadius: 4.2)
            color.withAlphaComponent(0.35).setFill()
            shape.fill()
            NSBezierPath(roundedRect: NSRect(x: body.maxX + 1, y: body.midY - 2.25, width: 1.75, height: 4.5),
                         xRadius: 0.9, yRadius: 0.9).fill()

            NSGraphicsContext.saveGraphicsState()
            shape.addClip()
            color.setFill()
            NSRect(x: body.minX, y: body.minY, width: body.width * CGFloat(level) / 100, height: body.height).fill()
            NSGraphicsContext.restoreGraphicsState()

            // Punch the content out, so it reads on the filled and on the empty part.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            var x = body.midX - contentWidth / 2
            if let text {
                let size = text.size()
                text.draw(at: NSPoint(x: x, y: body.midY - size.height / 2 + 0.25))
                x += textWidth
            }
            if let bolt {
                bolt.draw(in: NSRect(x: x, y: body.midY - bolt.size.height / 2, width: boltWidth, height: bolt.size.height),
                          from: .zero, operation: .destinationOut, fraction: 1)
            }
            return true
        }
        image.isTemplate = !isLow
        return image
    }
}
