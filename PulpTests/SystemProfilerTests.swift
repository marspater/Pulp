import Foundation
import Testing

struct SystemProfilerTests {
    @Test func finishedReportIsCompleteAndDoesNotWaitForTheClock() async {
        let start = ContinuousClock.now
        #expect(await SystemProfiler.output(of: "/bin/echo", ["ripe"], within: .seconds(20)) == Data("ripe\n".utf8))
        #expect(ContinuousClock.now - start < .seconds(10))
    }

    /// A helper that holds the same pipe, like this `sleep`, has to go, too. It tells us who it is through a file,
    /// since the report itself never arrives.
    @Test func stuckReportIsGivenUpEntirely() async throws {
        let pidFile = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: pidFile) }
        let start = ContinuousClock.now
        let script = #"echo half; sleep 20 & echo $! > "$0"; wait"#
        #expect(await SystemProfiler.output(of: "/bin/sh", ["-c", script, pidFile.path], within: .seconds(1)) == nil)
        #expect(ContinuousClock.now - start < .seconds(10))

        let written = try String(contentsOf: pidFile, encoding: .utf8)
        let helper = try #require(pid_t(written.trimmingCharacters(in: .whitespacesAndNewlines)))
        // Its new parent, launchd, needs a moment to bury it.
        let deadline = ContinuousClock.now + .seconds(5)
        while kill(helper, 0) == 0, ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
        #expect(kill(helper, 0) != 0)
    }

    @Test func missingToolIsNoReport() async {
        #expect(await SystemProfiler.output(of: "/usr/sbin/crystal_ball", [], within: .seconds(10)) == nil)
    }
}
