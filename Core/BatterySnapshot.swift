import Foundation
import IOKit.ps

nonisolated enum PowerSourceState: Sendable, Equatable {
    case discharging
    case charging
    /// On the charger but deliberately not charging: a charge limit, optimized charging, or a weak adapter.
    case holding
    case full

    var isPluggedIn: Bool { self != .discharging }
}

nonisolated enum PowerMonitorError: Error, Equatable {
    case unavailable
    case noBattery
    case malformed(String)
}

/// Everything the I/O Registry adds on top of the basic power source. Every field is optional because
/// Apple moves and removes these keys between releases, presumably for the exercise.
nonisolated struct ChargingMetrics: Sendable, Equatable {
    var adapterWatts: Int?
    /// Positive while charging, negative while draining.
    var batteryWatts: Double?
    var systemWatts: Double?
    var cycleCount: Int?
    /// Registry approximation. macOS shows its own smoothed figure, see `BatteryHealth`.
    var estimatedHealth: Int?
    var temperature: Double?
}

nonisolated struct BatteryHealth: Sendable, Equatable {
    var maximumCapacity: Int
}

nonisolated struct BatterySnapshot: Sendable, Equatable {
    var level: Int
    var state: PowerSourceState
    /// Until empty while discharging, until full while charging.
    var minutesRemaining: Int?
    var metrics = ChargingMetrics()

    /// macOS offers no charge limit below 80%, and only charges again once the level has dropped more than 5 points.
    /// A Mac that stops far below that isn't careful, it's underfed.
    var isHeldByLimit: Bool { state == .holding && level >= 74 }
}

// MARK: - Readings

/// One number for the details of the panel.
nonisolated struct Reading: Equatable {
    enum Kind { case maximumCapacity, cycleCount, system, temperature, charger, battery }
    let kind: Kind
    let value: Double
    var isEstimate = false
}

nonisolated extension BatterySnapshot {
    /// Two per row. On battery, the battery delivers exactly what the Mac uses, so that number is only shown once.
    func readings(health: BatteryHealth?) -> [Reading] {
        let capacity = health.map { Reading(kind: .maximumCapacity, value: Double($0.maximumCapacity)) }
            ?? metrics.estimatedHealth.map { Reading(kind: .maximumCapacity, value: Double($0), isEstimate: true) }
        let system = metrics.systemWatts ?? (state.isPluggedIn ? nil : metrics.batteryWatts.map(abs))
        return [
            capacity,
            metrics.cycleCount.map { Reading(kind: .cycleCount, value: Double($0)) },
            system.map { Reading(kind: .system, value: $0) },
            metrics.temperature.map { Reading(kind: .temperature, value: $0) },
            state.isPluggedIn ? metrics.adapterWatts.map { Reading(kind: .charger, value: Double($0)) } : nil,
            state.isPluggedIn ? metrics.batteryWatts.map { Reading(kind: .battery, value: $0) } : nil,
        ].compactMap(\.self)
    }
}

// MARK: - Parsing

nonisolated extension BatterySnapshot {
    /// `sources` are the descriptions from `IOPSGetPowerSourceDescription`.
    init(powerSources sources: [[String: Any]], registry: [String: Any]?) throws(PowerMonitorError) {
        guard let battery = sources.first(where: {
            $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType && $0[kIOPSIsPresentKey] as? Bool != false
        }) else { throw .noBattery }

        guard let current = battery.int(kIOPSCurrentCapacityKey) else { throw .malformed(kIOPSCurrentCapacityKey) }
        let maximum = battery.int(kIOPSMaxCapacityKey) ?? 100
        guard maximum > 0 else { throw .malformed(kIOPSMaxCapacityKey) }
        level = min(max(Int((Double(current) / Double(maximum) * 100).rounded()), 0), 100)

        let pluggedIn = battery[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
        if !pluggedIn {
            state = .discharging
        } else if battery[kIOPSIsChargedKey] as? Bool == true || level == 100 {
            state = .full
        } else if battery[kIOPSIsChargingKey] as? Bool == true {
            state = .charging
        } else {
            state = .holding
        }

        let minutes: Int? = switch state {
        case .discharging: battery.int(kIOPSTimeToEmptyKey)
        case .charging: battery.int(kIOPSTimeToFullChargeKey)
        case .holding, .full: nil
        }
        // -1 means "still calculating", 0 is reported right after a plug change, 65535 is the gauge's "unknown".
        // Three ways to shrug, and one battery knows them all.
        minutesRemaining = minutes.flatMap { (1..<65_535).contains($0) ? $0 : nil }

        metrics = registry.map { ChargingMetrics(registry: $0) } ?? ChargingMetrics()
    }
}

nonisolated extension ChargingMetrics {
    init(registry: [String: Any]) {
        // macOS 27 nests the raw capacities in BatteryData, earlier systems keep them at the top level.
        let nested = registry["BatteryData"] as? [String: Any] ?? [:]
        func value(_ key: String) -> Int? { registry.int(key) ?? nested.int(key) }

        if registry["ExternalConnected"] as? Bool == true {
            let adapters = registry["AppleRawAdapterDetails"] as? [[String: Any]] ?? []
            let best = registry.int("BestAdapterIndex") ?? 0
            adapterWatts = (registry["AdapterDetails"] as? [String: Any])?.int("Watts")
                ?? (adapters.indices.contains(best) ? adapters[best].int("Watts") : nil)
        }
        if let millivolts = value("Voltage"), let milliamps = value("Amperage") {
            batteryWatts = Double(millivolts) * Double(milliamps) / 1_000_000
        }
        if let load = (registry["PowerTelemetryData"] as? [String: Any])?.int("SystemLoad"), load > 0 {
            systemWatts = Double(load) / 1000
        }
        cycleCount = value("CycleCount")
        if let nominal = value("NominalChargeCapacity") ?? value("AppleRawMaxCapacity"),
           let design = value("DesignCapacity"), nominal > 200, design > 200 {
            estimatedHealth = min(Int((Double(nominal) / Double(design) * 100).rounded()), 100)
        }
        // Hundredths of a degree Celsius.
        temperature = value("Temperature").map { Double($0) / 100 }
    }
}

nonisolated extension BatteryHealth {
    /// Parses `system_profiler SPPowerDataType -json`.
    init?(profilerJSON data: Data) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["SPPowerDataType"] as? [[String: Any]],
              let info = items.lazy.compactMap({ $0["sppower_battery_health_info"] as? [String: Any] }).first,
              let text = info["sppower_battery_health_maximum_capacity"] as? String,
              let percent = Int(text.filter(\.isNumber)), (1...100).contains(percent)
        else { return nil }
        self.init(maximumCapacity: percent)
    }
}

nonisolated extension [String: Any] {
    /// The registry stores negative currents as huge unsigned numbers. `int64Value` wraps them back.
    /// Without it, an unplugged Mac would use about as much power as the Earth gets from the Sun.
    func int(_ key: String) -> Int? { (self[key] as? NSNumber).map { Int($0.int64Value) } }
}
