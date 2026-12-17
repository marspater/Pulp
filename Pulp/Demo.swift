#if DEBUG
import AppKit
import SwiftUI

/// Plays a fake battery through every event, since you can't unplug a charger from a test.
/// `Pulp -demo events` loops through the pop-ups, `-demo panel` shows the same story in the panel,
/// and `-demo stress` opens and closes everything 100 times and then goes idle, ready for `leaks`.
/// `-demo audit` holds every look still over a white, black and colourful background and prints where it is on screen,
/// so that a script can capture it and measure the contrast.
enum Demo {
    static func run(model: AppModel, statusItem: StatusItemController, popUp: PopUpController) -> Bool {
        // Xcode previews run the whole app in the background. They don't need a battery, or a Bluetooth prompt.
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return true }
        guard let mode = UserDefaults.standard.string(forKey: "demo") else { return false }
        // Screen-testing tools only list apps that have a Dock icon.
        NSApp.setActivationPolicy(.regular)
        let story = [
            reading(64, .charging, 52), reading(64, .discharging, 388), reading(19, .discharging, 47),
            reading(19, .charging, 110), reading(80, .holding), reading(100, .full), reading(64, .discharging, 388),
        ]
        Task {
            model.apply(story[1])
            model.apply([
                BluetoothDeviceBattery(id: "1", name: "AirPods Pro", kind: .headphones, left: 72, right: 80, chargingCase: 41),
                BluetoothDeviceBattery(id: "2", name: "Magic Mouse", kind: .mouse, main: 14),
            ])
            try? await Task.sleep(for: .seconds(1))
            if mode == "stress" {
                for round in 0..<100 {
                    statusItem.open()
                    model.apply(story[round % story.count])
                    try? await Task.sleep(for: .milliseconds(250))
                    statusItem.close()
                    try? await Task.sleep(for: .milliseconds(round.isMultiple(of: 2) ? 60 : 400))
                }
                return
            }
            if mode == "audit" {
                // One more than the list shows before it starts to scroll.
                model.apply(model.devices + [
                    BluetoothDeviceBattery(id: "3", name: "Magic Keyboard", kind: .keyboard, main: 88),
                    BluetoothDeviceBattery(id: "4", name: "Magic Trackpad", kind: .trackpad, main: 46),
                    BluetoothDeviceBattery(id: "5", name: "DualSense", kind: .gamepad, main: 31),
                    BluetoothDeviceBattery(id: "6", name: "Speaker", kind: .speaker),
                ])
                await audit(model: model, statusItem: statusItem, popUp: popUp, story: story)
                NSApp.terminate(nil)
            }
            if mode == "panel" { statusItem.open() }
            while true {
                for step in story {
                    try? await Task.sleep(for: .seconds(8))
                    model.apply(step)
                }
            }
        }
        return true
    }

    private static func audit(
        model: AppModel, statusItem: StatusItemController, popUp: PopUpController, story: [BatterySnapshot]
    ) async {
        // macOS doesn't pass its high contrast appearances on to SwiftUI, so both settings are forced by hand.
        // The plain look is forced too, or it would follow the settings of the Mac that runs the audit.
        let accommodations = [
            ("", Accommodations()), ("-contrast", Accommodations(increasesContrast: true)), ("-opaque", Accommodations(reducesTransparency: true)),
        ]
        let looks = [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)].flatMap { name, appearance in
            accommodations.map { (name + $0, appearance, $1) }
        }
        let backdrops: [(String, Gradient)] = [
            ("white", Gradient(colors: [.white])), ("black", Gradient(colors: [.black])),
            ("busy", DesignSystemGallery.wallpaper),
        ]
        let backdrop = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.level = NSWindow.Level(NSWindow.Level.popUpMenu.rawValue - 1)
        backdrop.isReleasedWhenClosed = false
        setlinebuf(stdout)

        /// Puts the backdrop behind whichever window just opened, then holds still.
        func hold(_ name: String, size: CGSize, _ colors: Gradient) async {
            let panels = NSApp.windows.compactMap { $0 as? GlassPanel }
            guard let panel = panels.first(where: { $0.isVisible && $0.frame.size == size.withRoomForShadow }) else { return }
            backdrop.contentView = NSHostingView(rootView: Rectangle().ignoresSafeArea()
                .foregroundStyle(LinearGradient(gradient: colors, startPoint: .topLeading, endPoint: .bottomTrailing)))
            backdrop.setFrame(panel.frame, display: true)
            backdrop.orderFrontRegardless()
            panel.onCancel = {}
            try? await Task.sleep(for: .seconds(1.2))
            let frame = panel.frame, top = (NSScreen.screens.first?.frame.maxY ?? 0) - frame.maxY
            print("AUDIT \(name) \(Int(frame.minX)),\(Int(top)),\(Int(frame.width)),\(Int(frame.height))")
            try? await Task.sleep(for: .seconds(1.5))
        }
        for (look, appearance, forced) in looks {
            NSApp.appearance = NSAppearance(named: appearance)
            GlassPanel.forcedAccommodations = forced
            for (index, (background, colors)) in backdrops.enumerated() {
                // Orange, red and green juice, each over another background.
                model.apply(story[[1, 0, 2][index]])
                statusItem.open(showingDetails: true)
                await hold("panel-\(look)-\(background)", size: BrandTheme.Size.panel, colors)
                model.selectedDeviceID = "1"
                await hold("device-\(look)-\(background)", size: BrandTheme.Size.panel, colors)
                statusItem.close()
                model.selectedDeviceID = nil
                try? await Task.sleep(for: .seconds(0.5))
                popUp.show([.unplugged, .pluggedIn, .low(19)][index])
                await hold("popup-\(look)-\(background)", size: BrandTheme.Size.popUp, colors)
                popUp.hide()
            }
        }
        backdrop.close()
    }

    private static func reading(_ level: Int, _ state: PowerSourceState, _ minutes: Int? = nil) -> BatterySnapshot {
        let plugged = state.isPluggedIn
        return BatterySnapshot(level: level, state: state, minutesRemaining: minutes, metrics: ChargingMetrics(
            adapterWatts: plugged ? 65 : nil, batteryWatts: plugged ? 42.4 : -9.8, systemWatts: 9.8,
            cycleCount: 297, estimatedHealth: 97, temperature: 28))
    }
}
#endif
