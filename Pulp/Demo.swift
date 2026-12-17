#if DEBUG
import AppKit

/// Plays a fake battery through every event, since you can't unplug a charger from a test.
/// `Pulp -demo events` loops through the pop-ups, `-demo panel` shows the same story in the panel,
/// and `-demo stress` opens and closes everything 100 times and then goes idle, ready for `leaks`.
enum Demo {
    static func run(model: AppModel, statusItem: StatusItemController) -> Bool {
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

    private static func reading(_ level: Int, _ state: PowerSourceState, _ minutes: Int? = nil) -> BatterySnapshot {
        let plugged = state.isPluggedIn
        return BatterySnapshot(level: level, state: state, minutesRemaining: minutes, metrics: ChargingMetrics(
            adapterWatts: plugged ? 65 : nil, batteryWatts: plugged ? 42.4 : -9.8, systemWatts: 9.8,
            cycleCount: 297, estimatedHealth: 97))
    }
}
#endif
