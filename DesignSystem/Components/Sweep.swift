import SwiftUI

/// Light that carries one fruit's colour into the next. Power arrives from the centre, everything else closes in from
/// the peel.
nonisolated struct Sweep: Equatable {
    /// The latest flavours, newest last. Position k - 1 to k is the wave from the one before the k-th into the k-th.
    private var flavors: [Flavor]
    private(set) var count = 0
    /// Runs after `count`. An interrupted wave runs to the end on screen before the next one sets off,
    /// because what is drawn follows `position`, which only SwiftUI knows mid-flight.
    private(set) var position = 0.0

    /// How far light from the centre goes, in radii of the fruit. Beyond 1, it runs on through the glass.
    let reach: Double

    init(_ flavor: Flavor, reach: Double = 1.35) {
        flavors = [flavor]
        self.reach = reach
    }

    var old: Flavor { flavors.dropLast().last ?? new }
    var new: Flavor { flavors[flavors.count - 1] }

    var isInward: Bool { new != .lime }
    /// Whether the light leaves the fruit.
    var spreads: Bool { !isInward && reach > 1.35 }

    func progress(at position: Double) -> Double { min(max(position - Double(count) + 1, 0), 1) }

    /// Where the light is, in radii of the fruit. It starts and ends far enough away not to show.
    func front(at position: Double) -> Double {
        let progress = progress(at: position)
        return isInward ? 1.35 - 1.7 * progress : -0.35 + (reach + 0.35) * progress
    }

    /// The wave that is on screen at `position`. At whole positions its light is outside the fruit, so the next one
    /// can take over unseen.
    func at(_ position: Double) -> Sweep {
        // Anything older than we remember shows the oldest wave we do, which is the only time it jumps.
        let back = min(count - Int(position.rounded(.up)), flavors.count - 2)
        guard back > 0 else { return self }
        var sweep = self
        sweep.flavors.removeLast(back)
        sweep.count -= back
        return sweep
    }

    mutating func start(towards flavor: Flavor) {
        // Two interruptions in a row still have a wave to finish. Nobody changes fruit that often.
        flavors = flavors.suffix(3) + [flavor]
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
