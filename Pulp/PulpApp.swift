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
        // A rebuilt or replaced Pulp lost its custom icon. Where it can't get it back, it says so and wears the default.
        let hasCustomIcon = AppIconChoice.hasCustomIcon
        if settings.appIcon.needsApplying(hasCustomIcon: hasCustomIcon), !settings.appIcon.apply(), !hasCustomIcon {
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
    var image: NSImage? { Bundle.main.image(forResource: assetName ?? "AppIcon") }

    /// The file `NSWorkspace.setIcon` leaves in the bundle. Yes, its name ends in a carriage return. Classic Mac OS sends its regards.
    static var hasCustomIcon: Bool { FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: "Icon\r").path) }

    /// Writes into the app's own folder, so it fails where that is read-only.
    func apply() -> Bool {
        #if DEBUG
        // Previews and the demo play with a pretend Mac. The real bundle stays as it was built.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" || UserDefaults.standard.string(forKey: "demo") != nil {
            return true
        }
        #endif
        return NSWorkspace.shared.setIcon(assetName == nil ? nil : image, forFile: Bundle.main.bundlePath, options: [])
    }
}
