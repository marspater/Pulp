import Foundation
import Testing

/// `source` and `registry` hold values captured from an Apple silicon MacBook on macOS 27.3 while charging.
/// The other situations are derived from them.
struct BatterySnapshotTests {
    private let source: [String: Any] = [
        "Type": "InternalBattery", "Is Present": true, "Power Source State": "AC Power",
        "Current Capacity": 47, "Max Capacity": 100, "Is Charging": true,
        "Time to Empty": 0, "Time to Full Charge": 69,
    ]
    private let registry: [String: Any] = [
        "Amperage": 4587, "Voltage": 12306, "CycleCount": 297, "MaxCapacity": 100,
        "ExternalConnected": true, "BestAdapterIndex": 0,
        "AdapterDetails": ["Watts": 65], "AppleRawAdapterDetails": [["Watts": 65]],
        "BatteryData": ["NominalChargeCapacity": 4478, "AppleRawMaxCapacity": 4351, "DesignCapacity": 4629],
        "PowerTelemetryData": ["SystemLoad": 5875, "SystemPowerIn": 62287],
    ]

    private func parse(_ changes: [String: Any], registry: [String: Any]? = nil) throws -> BatterySnapshot {
        try BatterySnapshot(powerSources: [source.merging(changes) { $1 }], registry: registry)
    }

    @Test func charging() throws {
        let snapshot = try parse([:], registry: registry)
        #expect(snapshot.level == 47)
        #expect(snapshot.state == .charging)
        #expect(snapshot.minutesRemaining == 69)
        #expect(snapshot.metrics.adapterWatts == 65)
        #expect(snapshot.metrics.cycleCount == 297)
        #expect(snapshot.metrics.estimatedHealth == 97)
        #expect(snapshot.metrics.temperature == nil)
        let battery = try #require(snapshot.metrics.batteryWatts)
        #expect(abs(battery - 56.4) < 0.1)
        #expect(snapshot.metrics.systemWatts == 5.875)
    }

    @Test func discharging() throws {
        var registry = registry
        registry["ExternalConnected"] = false
        // How the registry stores -812 mA.
        registry["Amperage"] = UInt64(bitPattern: -812)
        let snapshot = try parse(
            ["Power Source State": "Battery Power", "Is Charging": false, "Time to Empty": 312], registry: registry)
        #expect(snapshot.state == .discharging)
        #expect(snapshot.minutesRemaining == 312)
        #expect(snapshot.metrics.adapterWatts == nil)
        let battery = try #require(snapshot.metrics.batteryWatts)
        #expect(battery < 0 && battery > -11)
    }

    @Test func heldAtEightyPercent() throws {
        let snapshot = try parse(["Current Capacity": 80, "Is Charging": false, "Time to Full Charge": 0])
        #expect(snapshot.state == .holding)
        #expect(snapshot.state.isPluggedIn)
        #expect(snapshot.minutesRemaining == nil)
    }

    @Test func full() throws {
        #expect(try parse(["Current Capacity": 100, "Is Charging": false]).state == .full)
        #expect(try parse(["Current Capacity": 99, "Is Charged": true]).state == .full)
    }

    @Test(arguments: [-1, 0, 65_535]) func unknownTimeIsNotShown(minutes: Int) throws {
        #expect(try parse(["Time to Full Charge": minutes]).minutesRemaining == nil)
    }

    @Test func twoAdaptersUseTheActiveOne() {
        var registry = registry
        registry["AdapterDetails"] = nil
        registry["AppleRawAdapterDetails"] = [["Watts": 30], ["Watts": 140]]
        registry["BestAdapterIndex"] = 1
        #expect(ChargingMetrics(registry: registry).adapterWatts == 140)
        registry["BestAdapterIndex"] = 7
        #expect(ChargingMetrics(registry: registry).adapterWatts == nil)
    }

    @Test func missingAndCorruptFields() throws {
        #expect(ChargingMetrics(registry: [:]) == ChargingMetrics())
        let corrupt: [String: Any] = [
            "Voltage": "12V", "Amperage": 10, "AdapterDetails": 3, "ExternalConnected": true,
            "BatteryData": ["NominalChargeCapacity": 4478, "DesignCapacity": 0],
        ]
        #expect(ChargingMetrics(registry: corrupt) == ChargingMetrics())
        // The registry counts in hundredths of a degree.
        #expect(ChargingMetrics(registry: ["Temperature": 3021]) == ChargingMetrics(temperature: 30.21))
        #expect(ChargingMetrics(registry: ["Temperature": "warm"]) == ChargingMetrics())
        #expect(throws: PowerMonitorError.malformed("Current Capacity")) { try parse(["Current Capacity": "?"]) }
        #expect(throws: PowerMonitorError.malformed("Max Capacity")) { try parse(["Max Capacity": 0]) }
        #expect(try parse(["Current Capacity": 140]).level == 100)
    }

    @Test func desktopMacHasNoBattery() {
        #expect(throws: PowerMonitorError.noBattery) { try BatterySnapshot(powerSources: [], registry: nil) }
        #expect(throws: PowerMonitorError.noBattery) {
            try BatterySnapshot(powerSources: [["Type": "UPS", "Current Capacity": 50]], registry: nil)
        }
    }

    @Test func officialHealth() {
        let json = #"{"SPPowerDataType":[{"_name":"x"},{"sppower_battery_health_info":{"sppower_battery_health_maximum_capacity":"98%"}}]}"#
        #expect(BatteryHealth(profilerJSON: Data(json.utf8)) == BatteryHealth(maximumCapacity: 98))
        #expect(BatteryHealth(profilerJSON: Data("{}".utf8)) == nil)
        #expect(BatteryHealth(profilerJSON: Data()) == nil)
        for nonsense in [#""0%""#, #""101%""#, #""Good""#, "98", "null"] {
            #expect(BatteryHealth(profilerJSON: Data(json.replacing(#""98%""#, with: nonsense).utf8)) == nil)
        }
    }

    @Test func readingsOnBatteryShowTheLoadOnce() {
        let metrics = ChargingMetrics(adapterWatts: 65, batteryWatts: -9.8, systemWatts: 9.8, cycleCount: 297,
                                      estimatedHealth: 97, temperature: 28)
        var snapshot = BatterySnapshot(level: 64, state: .discharging, metrics: metrics)
        let health = BatteryHealth(maximumCapacity: 86)
        #expect(snapshot.readings(health: health).map(\.kind) == [.maximumCapacity, .cycleCount, .system, .temperature])
        #expect(snapshot.readings(health: health).first == Reading(kind: .maximumCapacity, value: 86))
        #expect(snapshot.readings(health: nil).first == Reading(kind: .maximumCapacity, value: 97, isEstimate: true))

        snapshot.metrics.systemWatts = nil
        #expect(snapshot.readings(health: nil)[2] == Reading(kind: .system, value: 9.8))

        snapshot.state = .charging
        #expect(snapshot.readings(health: nil).map(\.kind) == [.maximumCapacity, .cycleCount, .temperature, .charger, .battery])
    }
}
