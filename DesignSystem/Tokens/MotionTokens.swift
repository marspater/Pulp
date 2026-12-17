import SwiftUI

/// Every animation in the app, so that everything has the same weight.
/// With Reduce Motion on, all of them become one short ease-out without bounce.
enum MotionTokens {
    /// Cards and pop-ups arriving.
    static var arrive: Animation { resolve(.spring(duration: 0.5, bounce: 0.32)) }
    /// Cards and pop-ups leaving. Faster than arriving, and no bounce.
    static var leave: Animation { resolve(.spring(duration: 0.28, bounce: 0)) }
    /// Size changes, drawers, selection.
    static var morph: Animation { resolve(.spring(duration: 0.4, bounce: 0.2)) }
    /// The juice level. Slow enough to look like liquid.
    static var pour: Animation { resolve(.spring(duration: 0.9, bounce: 0.22)) }
    /// Light running through the fruit, once per change.
    static var sweep: Animation { resolve(.easeOut(duration: 0.95)) }
    /// The same light when it goes on through the glass of the pop-up.
    static var ripple: Animation { resolve(.timingCurve(0.3, 0.45, 0.6, 1, duration: 1.7)) }
    /// Hover and press.
    static var touch: Animation { resolve(.snappy(duration: 0.18)) }

    static var isReduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private static func resolve(_ spring: Animation) -> Animation { isReduced ? .easeOut(duration: 0.15) : spring }
}

extension AnyTransition {
    /// Content of a card coming in or out of focus.
    static var juicy: AnyTransition {
        MotionTokens.isReduced ? .opacity : .scale(scale: 0.86, anchor: .top).combined(with: .opacity)
    }
}
