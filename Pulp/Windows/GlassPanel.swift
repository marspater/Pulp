import AppKit
import SwiftUI

/// A clear, borderless window that never activates the app, so it can't take focus from what you are doing.
/// It is larger than its content. The glass grows inside it, and no window resize can make it jump.
final class GlassPanel: NSPanel {
    var onCancel: () -> Void = {}
    private let acceptsKey: Bool
    /// For the audit. Nil follows System Settings.
    static var forcedAccommodations: Accommodations?

    init(size: NSSize, acceptsKey: Bool) {
        self.acceptsKey = acceptsKey
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        // Liquid Glass brings its own shadow.
        hasShadow = false
        level = .popUpMenu
        animationBehavior = .none
        isReleasedWhenClosed = false
        // Pulp is never the active app, and the jokes need their footnotes.
        allowsToolTipsWhenApplicationIsInactive = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
    }

    override var canBecomeKey: Bool { acceptsKey }
    override func cancelOperation(_ sender: Any?) { onCancel() }
    /// Switching apps closes it, like any menu.
    override func resignKey() {
        super.resignKey()
        onCancel()
    }

    func present(_ view: some View) {
        // These windows are often not key, and would draw their controls as disabled.
        contentView = NSHostingView(rootView: view.environment(\.appearsActive, true)
            .environment(\.forcedAccommodations, Self.forcedAccommodations))
        orderFrontRegardless()
        if acceptsKey { makeKey() }
    }

    /// Dropping the content, not just hiding it, guarantees that nothing keeps animating.
    func tearDown() {
        orderOut(nil)
        contentView = nil
    }
}

extension CGSize {
    /// Glass casts a shadow outside its shape, and a window cuts off whatever sticks out.
    var withRoomForShadow: CGSize {
        CGSize(width: width + BrandTheme.Space.xl * 2, height: height + BrandTheme.Space.xl * 2)
    }
}

extension NSRect {
    /// Moves the rectangle inside `bounds`.
    func clamped(to bounds: NSRect) -> NSRect {
        NSRect(x: min(max(minX, bounds.minX), bounds.maxX - width),
               y: min(max(minY, bounds.minY), bounds.maxY - height), width: width, height: height)
    }
}
