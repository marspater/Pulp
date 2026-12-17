import Testing

struct AlertEngineTests {
    private func run(
        _ readings: [(Int, PowerSourceState)], rules: AlertRules = AlertRules()
    ) -> [PowerEvent] {
        var engine = AlertEngine()
        return readings.flatMap { engine.events(for: BatterySnapshot(level: $0.0, state: $0.1), rules: rules) }
    }

    @Test func firstReadingIsSilent() {
        #expect(run([(4, .discharging)]).isEmpty)
        #expect(run([(100, .full)]).isEmpty)
        #expect(run([(15, .discharging), (14, .discharging)]).isEmpty)
    }

    @Test func plugAndUnplug() {
        #expect(run([(50, .discharging), (50, .charging), (51, .charging), (51, .discharging)])
            == [.pluggedIn, .unplugged])
    }

    @Test func hoveringAroundTheThresholdFiresOnce() {
        #expect(run([(21, .discharging), (20, .discharging), (21, .discharging), (20, .discharging),
                     (22, .discharging), (19, .discharging)]) == [.low(20)])
    }

    @Test func rearmsAfterLeavingTheMargin() {
        #expect(run([(21, .discharging), (20, .discharging), (23, .discharging), (20, .discharging)])
            == [.low(20), .low(20)])
    }

    @Test func skippedLevelsStillFireAndOnlyOnce() {
        #expect(run([(26, .discharging), (9, .discharging), (8, .discharging), (4, .discharging)])
            == [.low(9), .low(4)])
    }

    @Test func replugWhileLowDoesNotRepeatTheWarning() {
        #expect(run([(21, .discharging), (20, .discharging), (20, .charging), (20, .discharging)])
            == [.low(20), .pluggedIn, .unplugged])
    }

    @Test func chargeLimitThenFull() {
        #expect(run([(78, .charging), (80, .charging), (79, .holding), (80, .holding), (99, .charging), (100, .full),
                     (99, .full), (100, .full)]) == [.chargeLimit(80), .full])
    }

    @Test func fullFiresOnceWhileTheLevelDrifts() {
        #expect(run([(99, .charging), (100, .full), (98, .full), (97, .full), (96, .full), (95, .full)]) == [.full])
        #expect(run([(99, .charging), (100, .full), (90, .discharging), (95, .charging), (100, .full)])
            == [.full, .unplugged, .pluggedIn, .full])
    }

    @Test func disabledAlertsStaySilent() {
        let off = AlertRules(low: 0, chargeLimit: 0, deviceLow: 0)
        #expect(run([(50, .discharging), (3, .discharging)], rules: off).isEmpty)
        #expect(run([(50, .charging), (95, .charging)], rules: off).isEmpty)
    }

    @Test func lowDeviceFiresOnceEvenAcrossReconnects() {
        var engine = AlertEngine()
        func mouse(_ level: Int?) -> [BluetoothDeviceBattery] { [.init(id: "m", name: "Mouse", main: level)] }
        let rules = AlertRules()
        #expect(engine.events(for: mouse(25), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(18), rules: rules) == [.deviceLow(name: "Mouse", kind: .other, level: 18)])
        #expect(engine.events(for: [], rules: rules).isEmpty)
        #expect(engine.events(for: mouse(nil), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(17), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(90), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(20), rules: rules) == [.deviceLow(name: "Mouse", kind: .other, level: 20)])
    }
}
