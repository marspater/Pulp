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

    @Test func interruptedSweepStartsOver() {
        var sweep = Sweep(.tangerine)
        sweep.start(towards: .lime)
        sweep.start(towards: .grapefruit)
        #expect(sweep.old == .lime && sweep.new == .grapefruit)
        // On screen, the first one was still half way.
        #expect(sweep.front(at: 0.5) > 1)
    }
}
