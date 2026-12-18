import Testing

struct SweepTests {
    /// A shader that is missing or doesn't compile draws nothing, without an error.
    @Test func shaderCompiles() async throws { try await Citrus.prepare() }

    @Test func powerArrivesFromTheCentre() {
        var sweep = Sweep(.tangerine)
        sweep.start(towards: .lime)
        #expect(sweep.front(at: sweep.position) < 0)
        sweep.finish()
        #expect(sweep.front(at: sweep.position) > 1)

        sweep.start(towards: .tangerine)
        #expect(sweep.front(at: sweep.position) > 1)
        sweep.finish()
        #expect(sweep.front(at: sweep.position) < 0)
    }

    /// A new flavour arriving mid-wave changes nothing on screen yet. The running wave finishes first.
    @Test func interruptedSweepRunsOn() {
        // What the screen shows at one position, with names, so that nobody has to remember what .2 was.
        struct Drawn: Equatable { let old: Flavor, new: Flavor, front: Double, spreads: Bool }
        func drawn(_ sweep: Sweep, at position: Double) -> Drawn {
            let wave = sweep.at(position)
            return Drawn(old: wave.old, new: wave.new, front: wave.front(at: position), spreads: wave.spreads)
        }
        var sweep = Sweep(.tangerine, reach: 11)
        sweep.start(towards: .lime)
        sweep.finish()
        let before = drawn(sweep, at: 0.5)
        sweep.start(towards: .grapefruit)
        sweep.finish()
        #expect(drawn(sweep, at: 0.5) == before)
        #expect(before.old == .tangerine && before.new == .lime && before.spreads)

        let again = drawn(sweep, at: 1.4)
        sweep.start(towards: .tangerine)
        sweep.finish()
        #expect(drawn(sweep, at: 1.4) == again)
        #expect(drawn(sweep, at: 0.5) == before)
        #expect(again.old == .lime && again.new == .grapefruit)

        let end = drawn(sweep, at: sweep.position)
        #expect(end.old == .grapefruit && end.new == .tangerine && end.front < 0)
    }

    @Test func historyHasEdges() {
        #expect(Sweep(.lime).at(0).count == 0)
        // The gallery holds a wave at its very start.
        var held = Sweep(.tangerine, reach: 11)
        held.start(towards: .lime)
        held.finish(at: 0)
        #expect(held.at(0).count == 1 && held.at(0).new == .lime && held.at(0).progress(at: 0) == 0)
        // Older than remembered: the oldest wave we kept, not yet started.
        var busy = Sweep(.lime)
        for flavor in [Flavor.tangerine, .lime, .grapefruit, .lemon, .lime, .tangerine] { busy.start(towards: flavor) }
        let oldest = busy.at(0.2)
        #expect(oldest.count == 4 && oldest.old == .grapefruit && oldest.new == .lemon && oldest.progress(at: 0.2) == 0)
    }
}
