import SwiftUI

/// Light that carries one fruit's colour into the next. Power arrives from the centre, everything else closes in from
/// the peel.
nonisolated struct Sweep: Equatable {
    private(set) var old: Flavor
    private(set) var new: Flavor
    private(set) var count = 0
    /// Runs after `count`. Every sweep starts where the last one ended, so it can be interrupted at any time.
    private(set) var position = 0.0

    init(_ flavor: Flavor) {
        old = flavor
        new = flavor
    }

    var isInward: Bool { new != .lime }

    /// Where the light is, in radii of the fruit. It starts and ends far enough away not to show.
    func front(at position: Double) -> Double {
        let progress = min(max(position - Double(count) + 1, 0), 1)
        return -0.35 + 1.7 * (isInward ? 1 - progress : progress)
    }

    mutating func start(towards flavor: Flavor) {
        old = new
        new = flavor
        count += 1
    }

    mutating func finish() { position = Double(count) }
}

/// Sweeps its content whenever the flavour changes.
struct SweepReader<Content: View>: View {
    let flavor: Flavor
    @ViewBuilder let content: (Sweep) -> Content
    @State private var sweep: Sweep

    init(flavor: Flavor, @ViewBuilder content: @escaping (Sweep) -> Content) {
        self.flavor = flavor
        self.content = content
        _sweep = State(initialValue: Sweep(flavor))
    }

    var body: some View {
        content(sweep).onChange(of: flavor) {
            sweep.start(towards: flavor)
            withAnimation(MotionTokens.sweep) { sweep.finish() }
        }
    }
}
