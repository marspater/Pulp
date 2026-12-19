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
    /// Warnings that came up in the dark or behind the lock screen, to be shown when somebody can see them.
    private var missedWarnings: [PowerEvent] = []
    private var screenObservation: NotificationCenter.ObservationToken?
    private lazy var popUp: PopUpController = PopUpController(model: model) { [weak self] event in
        self?.select(event)
        self?.statusItem.open()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.addSceneRepresentation(settingsScene)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = statusItem
        installMenu()
        UNUserNotificationCenter.current().delegate = self
        Task { try? await Citrus.prepare() }
        model.onEvent = { [weak self] in self?.announce($0) }
        let workspace = NSWorkspace.shared.notificationCenter
        Task { for await _ in workspace.messages(of: NSWorkspace.self, for: .screensDidSleep) { displayWentToSleep() } }
        Task { for await _ in workspace.messages(of: NSWorkspace.self, for: .screensDidWake) { displayWoke() } }
        // Waking often only gets as far as the lock screen. macOS names this one nowhere, but has posted it for years.
        // Once Pulp has been in front and left again, say after Settings, macOS would hold this one back.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(screenUnlocked), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil,
            suspensionBehavior: .deliverImmediately)
        screenObservation = NotificationCenter.default.addObserver(of: NSApplication.self, for: .didChangeScreenParameters) { [weak self] _ in
            self?.statusItem.screensChanged()
            self?.popUp.screensChanged()
        }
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

    /// No menu bar ever shows for Pulp, but without a menu ⌘W and ⌘Q do nothing in Settings.
    private func installMenu() {
        let commands = NSMenu()
        commands.addItem(withTitle: String(localized: "Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        commands.addItem(withTitle: String(localized: "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let item = NSMenuItem()
        item.submenu = commands
        let menu = NSMenu()
        menu.addItem(item)
        NSApp.mainMenu = menu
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

    // Nothing to await, but the protocol's signature is async. Without it, a click would never arrive here.
    // swiftlint:disable:next async_without_await
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        let identifier = response.notification.request.identifier
        model.selectedDeviceID = model.devices.first { "device-\($0.id)" == identifier }?.id
        statusItem.open()
    }

    private func announce(_ event: PowerEvent) {
        if event.isWarning, isDisplayAsleep || isScreenLocked {
            missedWarnings.append(event)
        } else if !isDisplayAsleep {
            // With the panel open there is no pop-up, so the panel turns to the fruit it happened to.
            if statusItem.isOpen, event.isNotable { select(event) }
            show(event)
        }
        if settings.sendsNotifications, event.isNotable {
            Task { await Notifier.send(event, snapshot: model.snapshot, voice: settings.voice, asBanner: !settings.showsPopUp) }
        }
    }

    private func show(_ event: PowerEvent) {
        if settings.playsSounds { event.playSound() }
        // With the panel open, its own fruit reacts.
        if settings.showsPopUp, !statusItem.isOpen { popUp.show(event) }
    }

    private func displayWoke() {
        isDisplayAsleep = false
        if !isScreenLocked { showMissedWarning() }
    }

    @objc private func screenUnlocked() {
        showMissedWarning()
    }

    private var isScreenLocked: Bool {
        (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true
    }

    private func showMissedWarning() {
        guard !missedWarnings.isEmpty else { return }
        // Still "locked" at this point means macOS hasn't caught up with its own unlock.
        let isFlagLate = isScreenLocked
        Task {
            // The last reading may be from before the lid closed.
            await model.refresh()
            // Gone dark again meanwhile: they wait for the next time.
            guard !isDisplayAsleep, isFlagLate || !isScreenLocked else { return }
            let missed = missedWarnings
            missedWarnings = []
            if missed.contains(.overheating), !model.isHot { model.forgetHeatWarning() }
            if let warning = PowerEvent.stillTrue(
                of: missed, snapshot: model.snapshot, devices: model.devices, isHot: model.isHot, rules: settings.rules) {
                show(warning)
            }
        }
    }

    /// Turns the panel to the fruit it happened to. Nil is this Mac.
    private func select(_ event: PowerEvent) {
        model.selectedDeviceID = if case .deviceLow(let id, _, _, _) = event {
            model.devices.first { $0.id == id }?.id
        } else {
            nil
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
        guard let old = try? Data(contentsOf: plist),
              var info = try? PropertyListSerialization.propertyList(from: old, format: nil) as? [String: Any]
        else { return .readOnly }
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
        // Already wearing it, and the signature holds: nothing to rewrite.
        guard needsApplying(bundleIconName: info["CFBundleIconName"] as? String) || !codesign(["--verify", "--strict"])
        else { return nil }
        guard FileManager.default.isWritableFile(atPath: app.appending(path: "Contents/MacOS").path) else { return .readOnly }
        // The picture older versions pasted onto the folder (`Icon\r`, yes, a carriage return) would hide the real one.
        if FileManager.default.fileExists(atPath: app.appending(path: "Icon\r").path) {
            NSWorkspace.shared.setIcon(nil, forFile: app.path, options: [])
        }
        info["CFBundleIconName"] = assetName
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
