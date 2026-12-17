import SwiftUI

/// Light that carries one fruit's colour into the next. Power arrives from the centre, everything else closes in from
/// the peel.
nonisolated struct Sweep: Equatable {
    private(set) var old: Flavor
    private(set) var new: Flavor
    private(set) var count = 0
    /// Runs after `count`. Every sweep starts where the last one ended, so it can be interrupted at any time
    /// and doesn't take it personally.
    private(set) var position = 0.0

    /// How far light from the centre goes, in radii of the fruit. Beyond 1, it runs on through the glass.
    let reach: Double

    init(_ flavor: Flavor, reach: Double = 1.35) {
        old = flavor
        new = flavor
        self.reach = reach
    }

    var isInward: Bool { new != .lime }
    /// Whether the light leaves the fruit.
    var spreads: Bool { !isInward && reach > 1.35 }

    func progress(at position: Double) -> Double { min(max(position - Double(count) + 1, 0), 1) }

    /// Where the light is, in radii of the fruit. It starts and ends far enough away not to show.
    func front(at position: Double) -> Double {
        let progress = progress(at: position)
        return isInward ? 1.35 - 1.7 * progress : -0.35 + (reach + 0.35) * progress
    }

    mutating func start(towards flavor: Flavor) {
        old = new
        new = flavor
        count += 1
    }

    mutating func finish(at progress: Double = 1) { position = Double(count) - 1 + progress }
}

/// Sweeps its content whenever the flavour changes.
struct SweepReader<Content: View>: View {
    let flavor: Flavor
    @ViewBuilder let content: (Sweep) -> Content
    @State private var sweep: Sweep

    init(_ sweep: Sweep, @ViewBuilder content: @escaping (Sweep) -> Content) {
        flavor = sweep.new
        self.content = content
        _sweep = State(initialValue: sweep)
    }

    var body: some View {
        content(sweep).onChange(of: flavor) {
            sweep.start(towards: flavor)
            withAnimation(sweep.spreads ? MotionTokens.ripple : MotionTokens.sweep) { sweep.finish() }
        }
    }
}
