import SwiftUI

/// Every animation in the app, so that everything has the same weight.
/// With Reduce Motion on, all of them become one short ease-out without bounce.
enum MotionTokens {
    /// The panel and pop-ups arriving.
    static var arrive: Animation { resolve(.spring(duration: 0.5, bounce: 0.32)) }
    /// The panel and pop-ups leaving. Faster than arriving, and no bounce.
    static var leave: Animation { resolve(.spring(duration: 0.28, bounce: 0)) }
    /// Size changes, drawers, selection.
    static var morph: Animation { resolve(.spring(duration: 0.4, bounce: 0.2)) }
    /// The juice level. Slow enough to look like liquid, fast enough not to look like marmalade.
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
    /// Words giving way to other words. The old ones are gone before the new ones show, so they never print over
    /// each other. Fades only, so it stays as it is with Reduce Motion.
    static var fadeThrough: AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeIn(duration: 0.18).delay(0.12)),
                    removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    /// A piece of glass with its content, coming in or out of focus. It grows out of `anchor`, the panel out of its beak.
    static func juicy(from anchor: UnitPoint = .top) -> AnyTransition {
        MotionTokens.isReduced ? .opacity : .scale(scale: 0.86, anchor: anchor).combined(with: .opacity)
    }
}
