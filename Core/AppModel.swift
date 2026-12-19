import AppKit
import Observation

/// The one source of truth. Readings come in through `apply`, events go out through `onEvent`.
@Observable
final class AppModel {
    let settings: AppSettings
    private(set) var snapshot: BatterySnapshot?
    private(set) var devices: [BluetoothDeviceBattery] = []
    private(set) var health: BatteryHealth?
    private(set) var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private(set) var isHot = false
    /// The last event and a counter, so that the same event twice in a row still animates.
    private(set) var lastEvent: (event: PowerEvent, count: Int)?
    /// Nil is this Mac.
    var selectedDeviceID: String?

    @ObservationIgnored var onEvent: (PowerEvent) -> Void = { _ in }
    @ObservationIgnored private let power = PowerMonitor()
    @ObservationIgnored private let observer = PowerSourceObserver()
    @ObservationIgnored private var peripherals: PeripheralMonitor?
    @ObservationIgnored private var engine = AlertEngine()
    /// False until `start`, so that a demo's readings aren't replaced by real ones.
    @ObservationIgnored private var isStarted = false
    /// Until the Mac has cooled right down. It likes to flap between warm and hot.
    @ObservationIgnored private var warnedHot = false
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var wakeObservation: NotificationCenter.ObservationToken?

    init(settings: AppSettings) {
        self.settings = settings
    }

    var selectedDevice: BluetoothDeviceBattery? { devices.first { $0.id == selectedDeviceID } }

    var flavor: Flavor {
        if let device = selectedDevice {
            // A device that keeps its level to itself gets the colour of not knowing, not the Mac's.
            return device.level.map { Flavor(deviceLevel: $0, lowThreshold: settings.rules.deviceLow) } ?? .tangerine
        }
        if isHot { return .grapefruit }
        return snapshot?.state.isPluggedIn == true ? .lime : batteryFlavor
    }

    /// What this Mac's fruit is on battery, even while it is plugged in.
    var batteryFlavor: Flavor {
        guard var snapshot else { return .tangerine }
        snapshot.state = .discharging
        return Flavor(snapshot: snapshot, lowThreshold: settings.rules.low, isLowPowerMode: isLowPowerMode)
    }

    func start() {
        isStarted = true
        tasks.append(Task { [changes = observer.changes] in
            await refresh()
            for await _ in changes { await refresh() }
        })
        tasks.append(Task {
            for await _ in NotificationCenter.default.messages(of: ProcessInfo.self, for: .powerStateDidChange) {
                isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        })
        tasks.append(Task {
            for await _ in NotificationCenter.default.messages(of: ProcessInfo.self, for: .thermalStateDidChange) {
                checkTemperature()
            }
        })
        // macOS only posts thermal changes to processes that have read the state once.
        checkTemperature()
        wakeObservation = NSWorkspace.shared.notificationCenter.addObserver(of: NSWorkspace.self, for: .didWake) { [weak self] _ in
            Task { await self?.refresh() }
            self?.peripherals?.refresh()
        }
        tasks.append(Task {
            for await enabled in Observations({ self.settings.showsDevices }) { setPeripherals(enabled: enabled) }
        })
    }

    func refresh() async {
        // A Mac without a battery throws here, and the interface shows devices only.
        guard isStarted, let reading = try? await power.snapshot() else { return }
        apply(reading)
    }

    /// Runs while the panel is open. The caller's task is cancelled when it closes.
    func refreshWhileVisible() async {
        peripherals?.refresh()
        // On its own, so that the live numbers never wait for a report.
        if isStarted { Task { health = await power.officialHealth() } }
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(3), tolerance: .seconds(1))
        }
    }

    func apply(_ reading: BatterySnapshot) {
        let events = engine.events(for: reading, rules: settings.rules)
        if snapshot != reading { snapshot = reading }
        events.forEach(send)
    }

    func apply(_ devices: [BluetoothDeviceBattery]) {
        let events = engine.events(for: devices, rules: settings.rules)
        if self.devices != devices { self.devices = devices }
        if selectedDevice == nil { selectedDeviceID = nil }
        events.forEach(send)
    }

    private func send(_ event: PowerEvent) {
        if case .low = event { settings.quip += 1 }
        lastEvent = (event, (lastEvent?.count ?? 0) + 1)
        onEvent(event)
    }

    /// A heat warning that nobody saw doesn't count, so the next one may speak.
    func forgetHeatWarning() {
        warnedHot = false
    }

    private func checkTemperature() {
        let state = ProcessInfo.processInfo.thermalState
        isHot = state == .serious || state == .critical
        if isHot, !warnedHot {
            warnedHot = true
            send(.overheating)
        } else if state == .nominal {
            warnedHot = false
        }
    }

    private func setPeripherals(enabled: Bool) {
        if enabled, peripherals == nil {
            peripherals = PeripheralMonitor { [weak self] in self?.apply($0) }
        } else if !enabled, let monitor = peripherals {
            monitor.stop()
            peripherals = nil
            apply([])
        }
    }
}
