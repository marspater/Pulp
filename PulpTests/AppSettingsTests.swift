import Foundation
import Testing

@MainActor
struct AppSettingsTests {
    @Test func theFirstLaunchAsksForNothing() throws {
        let settings = AppSettings(defaults: try .empty())
        // Turning this on makes macOS ask for Bluetooth access.
        #expect(!settings.showsDevices)
        #expect(settings.showsPopUp && settings.sendsNotifications && settings.playsSounds)
        #expect(settings.rules == AlertRules())
        #expect(settings.menuBarStyle == .percentage && settings.popUpPosition == .top)
    }

    @Test func everythingSurvivesARestart() throws {
        let defaults = try UserDefaults.empty()
        let before = AppSettings(defaults: defaults)
        before.menuBarStyle = .hidden
        before.popUpPosition = .bottomRight
        before.showsPopUp = false
        before.sendsNotifications = false
        before.playsSounds = false
        before.showsDevices = true
        before.isSerious = true
        before.quip = 7
        // Zero means off, and must not come back as "never set".
        before.rules = AlertRules(low: 0, chargeLimit: 95, deviceLow: 0)

        let after = AppSettings(defaults: defaults)
        #expect(after.menuBarStyle == .hidden)
        #expect(after.popUpPosition == .bottomRight)
        #expect(!after.showsPopUp && !after.sendsNotifications && !after.playsSounds)
        #expect(after.showsDevices && after.isSerious)
        #expect(after.quip == 7)
        #expect(after.rules == before.rules)
    }

    @Test func nonsenseFallsBackToTheDefault() throws {
        let defaults = try UserDefaults.empty()
        defaults.set("durian", forKey: "menuBarStyle")
        defaults.set("under the desk", forKey: "popUpPosition")
        defaults.set("a lot", forKey: "lowThreshold")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.menuBarStyle == .percentage)
        #expect(settings.popUpPosition == .top)
        #expect(settings.rules.low == AlertRules().low)
    }
}

extension UserDefaults {
    /// Never the real ones. The tests would change somebody's settings, and that somebody is us.
    /// With a path as its name, a suite lives in that file, and the temporary folder cleans up after itself.
    static func empty() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: URL.temporaryDirectory.appending(path: "PulpTests-\(UUID().uuidString)").path))
    }
}
