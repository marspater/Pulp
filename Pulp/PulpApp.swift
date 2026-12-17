import AppKit
import SwiftUI

@main
enum PulpApp {
    private static let delegate = AppDelegate()

    static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var model = AppModel(settings: settings)
    private lazy var settingsScene = NSHostingSceneRepresentation { [settings] in
        Settings { SettingsView(settings: settings) }
    }
    private lazy var statusItem: StatusItemController = StatusItemController(model: model) { [weak self] in
        self?.popUp.hide()
    } openSettings: { [weak self] in
        NSApp.activate()
        self?.settingsScene.environment.openSettings()
    }
    private var isDisplayAsleep = false
    private lazy var popUp: PopUpController = PopUpController(model: model) { [weak self] in self?.statusItem.open() }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.addSceneRepresentation(settingsScene)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = statusItem
        model.onEvent = { [weak self] in self?.announce($0) }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(displayWentToSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(displayWokeUp), name: NSWorkspace.screensDidWakeNotification, object: nil)
        #if DEBUG
        if Demo.run(model: model, statusItem: statusItem) { return }
        #endif
        model.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { statusItem.open() }
        return false
    }

    private func announce(_ event: PowerEvent) {
        // Nobody is looking while the display sleeps. Notification Center keeps the event for later.
        if !isDisplayAsleep {
            if settings.playsSounds { event.playSound() }
            // With the panel open, its own fruit reacts.
            if settings.showsPopUp, !statusItem.isOpen { popUp.show(event) }
        }
        if settings.sendsNotifications, event.isNotable {
            Task { await Notifier.send(event, snapshot: model.snapshot, asBanner: !settings.showsPopUp) }
        }
    }

    /// Nothing may draw while nobody can see it.
    @objc private func displayWentToSleep() {
        isDisplayAsleep = true
        popUp.hide()
        statusItem.close(animated: false)
    }

    @objc private func displayWokeUp() { isDisplayAsleep = false }
}
