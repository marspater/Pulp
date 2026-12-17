import Foundation
import Testing

struct SystemProfilerTests {
    @Test func finishedReportIsCompleteAndDoesNotWaitForTheClock() async {
        let start = ContinuousClock.now
        #expect(await SystemProfiler.output(of: "/bin/echo", ["ripe"], within: .seconds(20)) == Data("ripe\n".utf8))
        #expect(ContinuousClock.now - start < .seconds(10))
    }

    /// `system_profiler` starts helpers that write into the same pipe, like this `sleep`. They have to go, too.
    @Test func stuckReportIsGivenUpEntirely() async {
        let start = ContinuousClock.now
        #expect(await SystemProfiler.output(of: "/bin/sh", ["-c", "echo half; sleep 20; true"], within: .milliseconds(200)) == nil)
        #expect(ContinuousClock.now - start < .seconds(10))
    }

    @Test func missingToolIsNoReport() async {
        #expect(await SystemProfiler.output(of: "/usr/sbin/crystal_ball", [], within: .seconds(10)) == nil)
    }
}
