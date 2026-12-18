import AppKit
import SwiftUI
import UserNotifications

@main
enum PulpApp {
    private static let delegate = AppDelegate()

    static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private let settings = AppSettings()
    private lazy var model = AppModel(settings: settings)
    private lazy var settingsScene = NSHostingSceneRepresentation { [settings] in
        Settings { SettingsView(settings: settings) }
    }
    // The types look redundant. Without them, these two wait for each other to say what they are.
    private lazy var statusItem: StatusItemController = StatusItemController(model: model) { [weak self] in
        self?.popUp.hide()
    } openSettings: { [weak self] in
        // `NSApp.activate()` only asks. Clicking a panel that never activates Pulp doesn't count as using Pulp,
        // so macOS said no, and Settings waited politely behind everything else. Naming the app in front helps.
        NSRunningApplication.current.activate(from: NSWorkspace.shared.frontmostApplication ?? .current)
        self?.settingsScene.environment.openSettings()
    }
    private var isDisplayAsleep = false
    private lazy var popUp: PopUpController = PopUpController(model: model) { [weak self] in self?.statusItem.open() }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.addSceneRepresentation(settingsScene)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = statusItem
        UNUserNotificationCenter.current().delegate = self
        Task { try? await Citrus.prepare() }
        model.onEvent = { [weak self] in self?.announce($0) }
        let workspace = NSWorkspace.shared.notificationCenter
        Task { for await _ in workspace.messages(of: NSWorkspace.self, for: .screensDidSleep) { displayWentToSleep() } }
        Task { for await _ in workspace.messages(of: NSWorkspace.self, for: .screensDidWake) { isDisplayAsleep = false } }
        #if DEBUG
        if Demo.run(model: model, statusItem: statusItem) { return }
        #endif
        // A rebuilt or replaced Pulp names the default icon again. Where it can't change that, it wears the default.
        let plist = NSDictionary(contentsOf: Bundle.main.bundleURL.appending(path: "Contents/Info.plist"))
        if settings.appIcon.needsApplying(bundleIconName: plist?["CFBundleIconName"] as? String), settings.appIcon.apply() != nil {
            settings.appIcon = .split
        }
        model.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // Also with Settings open. That's where people read that opening Pulp again helps.
        statusItem.open()
        return false
    }

    /// Without this, macOS shows no banners while Settings is in front. The quiet ones get through without asking.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        notification.request.content.interruptionLevel == .passive ? .list : [.banner, .list]
    }

    private func announce(_ event: PowerEvent) {
        // Nobody is looking while the display sleeps. Notification Center keeps the event for later.
        if !isDisplayAsleep {
            if settings.playsSounds { event.playSound() }
            // With the panel open, its own fruit reacts.
            if settings.showsPopUp, !statusItem.isOpen { popUp.show(event) }
        }
        if settings.sendsNotifications, event.isNotable {
            Task { await Notifier.send(event, snapshot: model.snapshot, voice: settings.voice, asBanner: !settings.showsPopUp) }
        }
    }

    /// Nothing may draw while nobody can see it.
    private func displayWentToSleep() {
        isDisplayAsleep = true
        popUp.hide()
        statusItem.close(animated: false)
    }
}

extension AppIconChoice {
    /// The look without dark or tinted. A picture can only hold one.
    var image: NSImage? { Bundle.main.image(forResource: assetName) }

    /// Names the icon in the app's own Info.plist and signs the app again, so the icon keeps the dark, clear
    /// and tinted styles of macOS. Nil when it worked. Otherwise leaves the app as it was, whenever it still can.
    func apply() -> AppIconFailure? {
        #if DEBUG
        // Previews and the demo play with a pretend Mac. The real bundle stays as it was built.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" || UserDefaults.standard.string(forKey: "demo") != nil {
            return nil
        }
        #endif
        let app = Bundle.main.bundleURL, plist = app.appending(path: "Contents/Info.plist")
        guard FileManager.default.isWritableFile(atPath: app.appending(path: "Contents/MacOS").path),
              let old = try? Data(contentsOf: plist),
              var info = try? PropertyListSerialization.propertyList(from: old, format: nil) as? [String: Any]
        else { return .readOnly }
        // The picture older versions pasted onto the folder (`Icon\r`, yes, a carriage return) would hide the real one.
        if FileManager.default.fileExists(atPath: app.appending(path: "Icon\r").path) {
            NSWorkspace.shared.setIcon(nil, forFile: app.path, options: [])
        }
        info["CFBundleIconName"] = assetName
        func codesign(_ arguments: [String]) -> Bool {
            let codesign = Process()
            codesign.executableURL = URL(filePath: "/usr/bin/codesign")
            codesign.arguments = arguments + [app.path]
            codesign.standardOutput = FileHandle.nullDevice
            codesign.standardError = FileHandle.nullDevice
            guard (try? codesign.run()) != nil else { return false }
            codesign.waitUntilExit()
            return codesign.terminationStatus == 0
        }
        // Keeping the flags keeps the hardened runtime.
        let sign = ["--force", "--sign", "-", "--preserve-metadata=entitlements,flags,requirements"]
        let written = (try? PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: plist, options: .atomic)) != nil
        guard written, codesign(sign) else {
            // A changed plist breaks the old signature. Putting it back mends it, unless codesign gave up halfway.
            try? old.write(to: plist, options: .atomic)
            return codesign(["--verify", "--strict"]) || codesign(sign) ? .unchanged : .damaged
        }
        // Without a fresh date, Finder and the Dock keep showing the old icon.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: app.path)
        return nil
    }
}
