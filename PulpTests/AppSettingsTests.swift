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
        #expect(settings.appIcon == .split)
    }

    @Test func everythingSurvivesARestart() throws {
        let defaults = try UserDefaults.empty()
        let before = AppSettings(defaults: defaults)
        before.menuBarStyle = .hidden
        before.appIcon = .photo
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
        #expect(after.appIcon == .photo)
        #expect(after.popUpPosition == .bottomRight)
        #expect(!after.showsPopUp && !after.sendsNotifications && !after.playsSounds)
        #expect(after.showsDevices && after.isSerious)
        #expect(after.quip == 7)
        #expect(after.rules == before.rules)
    }

    @Test func nonsenseFallsBackToTheDefault() throws {
        let defaults = try UserDefaults.empty()
        defaults.set("durian", forKey: "menuBarStyle")
        defaults.set("kumquat", forKey: "appIcon")
        defaults.set("under the desk", forKey: "popUpPosition")
        defaults.set("a lot", forKey: "lowThreshold")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.menuBarStyle == .percentage)
        #expect(settings.appIcon == .split)
        #expect(settings.popUpPosition == .top)
        #expect(settings.rules.low == AlertRules().low)

        defaults.set(-1, forKey: "quip")
        defaults.set(Int.max, forKey: "lowThreshold")
        defaults.set(Int.min, forKey: "chargeLimit")
        let outOfRange = AppSettings(defaults: defaults)
        #expect(outOfRange.quip == 0)
        #expect(outOfRange.rules.low == 1_000_000)
        #expect(outOfRange.rules.chargeLimit == 0)
    }

    /// Launch only re-signs the bundle when it names another icon than the chosen one.
    @Test func launchFixesOnlyWhatARebuildUndid() {
        #expect(!AppIconChoice.split.needsApplying(bundleIconName: "AppIcon"))
        #expect(AppIconChoice.split.needsApplying(bundleIconName: "AppIconWheel"))
        #expect(AppIconChoice.wheel.needsApplying(bundleIconName: "AppIcon"))
        #expect(!AppIconChoice.photo.needsApplying(bundleIconName: "AppIconPhoto"))
        #expect(AppIconChoice.split.needsApplying(bundleIconName: nil))
    }

    /// A renamed icon would leave its choice wearing nothing, quietly.
    @Test func everyAlternateIsInTheAssetCatalog() throws {
        #expect(AppIconChoice.split.assetName == "AppIcon")
        let alternates = AppIconChoice.allCases.dropFirst().map(\.assetName)
        for name in AppIconChoice.allCases.map(\.assetName) {
            let folder = DesignRulesTests.root.appending(path: "Pulp/\(name).icon/icon.json")
            #expect(FileManager.default.fileExists(atPath: folder.path), "\(name)")
        }
        let project = try String(contentsOf: DesignRulesTests.root.appending(path: "Pulp.xcodeproj/project.xcproj"), encoding: .utf8)
        #expect(project.contains("\"ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES\": \"\(alternates.joined(separator: " "))\""))
    }
}

extension UserDefaults {
    /// Never the real ones. The tests would change somebody's settings, and that somebody is us.
    /// With a path as its name, a suite lives in that file, and the temporary folder cleans up after itself.
    static func empty() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: URL.temporaryDirectory.appending(path: "PulpTests-\(UUID().uuidString)").path))
    }
}
