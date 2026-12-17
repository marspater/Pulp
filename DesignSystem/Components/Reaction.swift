import SwiftUI

/// How the fruit reacts to an event. Each one has its own silhouette of movement.
enum Reaction {
    case splash, sag, spin, shiver

    init?(_ event: PowerEvent) {
        switch event {
        case .pluggedIn: self = .splash
        case .unplugged: self = .sag
        case .full, .chargeLimit: self = .spin
        case .low, .overheating, .deviceLow: self = .shiver
        }
    }

    fileprivate var squash: Double {
        switch self { case .splash: 0.16; case .sag: -0.12; case .spin: 0.1; case .shiver: 0.04 }
    }
    fileprivate var twist: Double {
        switch self { case .splash: 18; case .sag: -12; case .spin: 72; case .shiver: 0 }
    }
    fileprivate var shake: Double { self == .shiver ? 7 : 0 }
}

private struct Squash {
    var x = 1.0
    var y = 1.0
    var angle = 0.0
    var offset = 0.0
}

private struct ReactionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reaction: Reaction?
    let trigger: Int

    func body(content: Content) -> some View {
        let reaction = reduceMotion ? nil : reaction
        let squash = reaction?.squash ?? 0
        let twist = reaction?.twist ?? 0
        let shake = reaction?.shake ?? 0
        content.keyframeAnimator(initialValue: Squash(), trigger: trigger) { view, value in
            view.scaleEffect(x: value.x, y: value.y)
                .rotationEffect(.degrees(value.angle))
                .offset(x: value.offset)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                SpringKeyframe(1 + squash, duration: 0.16, spring: .snappy)
                SpringKeyframe(1 - squash / 2, duration: 0.16, spring: .snappy)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
            KeyframeTrack(\.y) {
                SpringKeyframe(1 - squash, duration: 0.16, spring: .snappy)
                SpringKeyframe(1 + squash / 2, duration: 0.16, spring: .snappy)
                SpringKeyframe(1, duration: 0.5, spring: .bouncy)
            }
            KeyframeTrack(\.angle) {
                SpringKeyframe(twist, duration: 0.3, spring: .snappy)
                SpringKeyframe(0, duration: 0.6, spring: .bouncy)
            }
            KeyframeTrack(\.offset) {
                CubicKeyframe(shake, duration: 0.07)
                CubicKeyframe(-shake, duration: 0.09)
                CubicKeyframe(shake / 2, duration: 0.09)
                CubicKeyframe(-shake / 3, duration: 0.09)
                CubicKeyframe(0, duration: 0.1)
            }
        }
    }
}

extension View {
    func reacts(_ reaction: Reaction?, trigger: Int) -> some View {
        modifier(ReactionModifier(reaction: reaction, trigger: trigger))
    }
}
