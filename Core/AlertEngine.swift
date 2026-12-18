import Foundation

nonisolated enum PowerEvent: Sendable, Equatable {
    case pluggedIn
    case unplugged
    case low(Int)
    case chargeLimit(Int)
    case full
    case overheating
    case deviceLow(name: String, kind: BluetoothDeviceBattery.Kind, level: Int)
}

nonisolated struct AlertRules: Sendable, Equatable {
    /// Zero turns an alert off.
    var low = 20
    var chargeLimit = 80
    var deviceLow = 20
}

/// Turns battery readings into events. Each threshold fires once and re-arms only after the level has moved
/// `margin` points away again, so hovering around a trigger can't spam, and a reading that skips over a
/// threshold still fires it. Nobody trusts a battery that cries wolf at 20, 19, 20 and 19%.
nonisolated struct AlertEngine: Sendable {
    static let margin = 3

    private var previous: BatterySnapshot?
    private var firedLow: Set<Int> = []
    private var firedLimit = false
    private var firedFull = false
    private var firedDevices: Set<String> = []

    mutating func events(for snapshot: BatterySnapshot, rules: AlertRules) -> [PowerEvent] {
        defer { previous = snapshot }
        let level = snapshot.level
        var events: [PowerEvent] = []

        if let previous, previous.state.isPluggedIn != snapshot.state.isPluggedIn {
            events.append(snapshot.state.isPluggedIn ? .pluggedIn : .unplugged)
        }

        firedLow = firedLow.filter { level < $0 + Self.margin }
        if !snapshot.state.isPluggedIn, rules.low > 0 {
            let crossed = Set([rules.low, 10, 5].filter { $0 <= rules.low && level <= $0 })
            if !crossed.isSubset(of: firedLow) { events.append(.low(level)) }
            firedLow.formUnion(crossed)
        }

        // Once per plug-in: macOS's own charge limit lets the level sag and refill on the charger all day long.
        if !snapshot.state.isPluggedIn, level <= rules.chargeLimit - Self.margin { firedLimit = false }
        if snapshot.state.isPluggedIn, (1..<100).contains(rules.chargeLimit), level >= rules.chargeLimit, !firedLimit {
            firedLimit = true
            // Holding or full, the Mac has already stopped by itself. Nothing to unplug.
            if snapshot.state == .charging { events.append(.chargeLimit(level)) }
        }

        // A full battery may sink to 95% on the charger and still call itself full. It said so once, that's enough.
        if level <= 100 - Self.margin, snapshot.state != .full { firedFull = false }
        if snapshot.state == .full, !firedFull {
            firedFull = true
            events.append(.full)
        }

        // The first reading only sets the baseline: launching at 15% or at 100% is not news.
        return previous == nil ? [] : events
    }

    mutating func events(for devices: [BluetoothDeviceBattery], rules: AlertRules) -> [PowerEvent] {
        devices.compactMap { device in
            guard rules.deviceLow > 0, let level = device.level else { return nil }
            if level >= rules.deviceLow + Self.margin { firedDevices.remove(device.id) }
            guard level <= rules.deviceLow, firedDevices.insert(device.id).inserted else { return nil }
            return .deviceLow(name: device.name, kind: device.kind, level: level)
        }
    }
}
