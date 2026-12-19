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

    /// A day behind macOS's own 80% limit: up, hold, sag to 74, back up, hold, then a top-up to 100 and a slow sink.
    @Test func macOSChargeLimitNagsOncePerPlugIn() {
        func day(reachingTheLimitAs arrival: PowerSourceState) -> [(Int, PowerSourceState)] {
            (70...79).map { ($0, .charging) } + [(80, arrival), (80, .holding)]
                + (74...79).reversed().map { ($0, .holding) }
                + (75...79).map { ($0, .charging) } + [(80, .charging), (80, .holding)]
                + (81...99).map { ($0, .charging) } + [(100, .full)] + (80...99).reversed().map { ($0, .holding) }
        }
        #expect(run(day(reachingTheLimitAs: .charging)) == [.chargeLimit(80), .full])
        // Already holding at the threshold: macOS beat Pulp to it, so the refills and the top-up stay quiet too.
        #expect(run(day(reachingTheLimitAs: .holding)) == [.full])
        // Sagging, or sinking back after a top-up, the Mac still isn't charging on purpose, not for lack of watts.
        #expect(day(reachingTheLimitAs: .holding).filter { $0.1 == .holding }
            .allSatisfy { BatterySnapshot(level: $0.0, state: $0.1).isHeldByLimit })
        #expect(!BatterySnapshot(level: 47, state: .holding).isHeldByLimit)

        // Only a trip on battery past the margin re-arms it.
        let away: [(Int, PowerSourceState)] = [(78, .charging), (80, .charging), (78, .discharging), (80, .charging)]
        #expect(run(away) == [.chargeLimit(80), .unplugged, .pluggedIn])
        #expect(run(away + [(77, .discharging), (80, .charging)])
            == [.chargeLimit(80), .unplugged, .pluggedIn, .unplugged, .pluggedIn, .chargeLimit(80)])
    }

    @Test func aTripSleptThroughStillRearmsTheChargeLimit() {
        #expect(run([(78, .charging), (80, .charging), (79, .discharging), (75, .charging), (80, .charging)])
            == [.chargeLimit(80), .unplugged, .pluggedIn, .chargeLimit(80)])
    }

    @Test func aRaisedChargeLimitSpeaksUpAgainAndALoweredOneDoesNot() {
        var engine = AlertEngine()
        func charging(_ level: Int, limit: Int) -> [PowerEvent] {
            engine.events(for: BatterySnapshot(level: level, state: .charging), rules: AlertRules(chargeLimit: limit))
        }
        #expect(charging(79, limit: 80).isEmpty)
        #expect(charging(80, limit: 80) == [.chargeLimit(80)])
        #expect(charging(80, limit: 90).isEmpty)
        #expect(charging(90, limit: 90) == [.chargeLimit(90)])
        #expect(charging(91, limit: 70).isEmpty)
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

    @Test func aMissedWarningIsShownOnlyWhileItIsStillTrue() {
        let mouse = PowerEvent.deviceLow(id: "m", name: "Mouse", kind: .other, level: 18)
        let missed: [PowerEvent] = [.low(20), mouse, .overheating]
        func shown(level: Int, _ state: PowerSourceState = .discharging, mouse: Int? = 12, isHot: Bool = false) -> PowerEvent? {
            PowerEvent.stillTrue(of: missed, snapshot: BatterySnapshot(level: level, state: state),
                                 devices: [.init(id: "m", name: "Mouse", main: mouse)], isHot: isHot, rules: AlertRules())
        }
        #expect(shown(level: 12, isHot: true) == .low(12))
        #expect(shown(level: 20, .charging, isHot: true) == .overheating)
        #expect(shown(level: 50) == .deviceLow(id: "m", name: "Mouse", kind: .other, level: 12))
        #expect(shown(level: 50, mouse: 90) == nil)
        #expect(shown(level: 50, mouse: nil) == nil)
        // A namesake's empty battery is none of its business.
        #expect(PowerEvent.stillTrue(of: missed, snapshot: nil, devices: [.init(id: "other", name: "Mouse", main: 3)],
                                     isHot: false, rules: AlertRules()) == nil)
        // Off stays off, even at zero.
        #expect(PowerEvent.stillTrue(of: missed, snapshot: BatterySnapshot(level: 0, state: .discharging),
                                     devices: [.init(id: "m", name: "Mouse", main: 0)],
                                     isHot: false, rules: AlertRules(low: 0, deviceLow: 0)) == nil)
    }

    @Test func lowDeviceFiresOnceEvenAcrossReconnects() {
        var engine = AlertEngine()
        func mouse(_ level: Int?) -> [BluetoothDeviceBattery] { [.init(id: "m", name: "Mouse", main: level)] }
        let rules = AlertRules()
        #expect(engine.events(for: mouse(25), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(18), rules: rules) == [.deviceLow(id: "m", name: "Mouse", kind: .other, level: 18)])
        #expect(engine.events(for: [], rules: rules).isEmpty)
        #expect(engine.events(for: mouse(nil), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(17), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(90), rules: rules).isEmpty)
        #expect(engine.events(for: mouse(20), rules: rules) == [.deviceLow(id: "m", name: "Mouse", kind: .other, level: 20)])
    }
}
