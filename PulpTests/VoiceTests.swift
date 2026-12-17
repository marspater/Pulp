import AppKit
import Testing

/// A joke that wraps is a paragraph.
struct VoiceTests {
    private let voice = Voice()
    nonisolated private static let states: [PowerSourceState] = [.discharging, .charging, .holding, .full]
    /// The longest time that fits on a battery, and the widest one to write.
    private static func snapshot(_ state: PowerSourceState) -> BatterySnapshot {
        BatterySnapshot(level: 100, state: state, minutesRemaining: 23 * 60 + 58)
    }
    nonisolated private static let events: [PowerEvent] = [
        .pluggedIn, .unplugged, .low(20), .low(8), .chargeLimit(95), .full, .overheating,
    ]

    /// Next to the big fruit.
    private static let heroSpace = BrandTheme.Size.panel.width - 4 * BrandTheme.Space.xs - BrandTheme.Size.heroRing - BrandTheme.Space.m

    private func width(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        return text.split(separator: "\n").map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
    }

    @Test(arguments: states)
    func panelFits(state: PowerSourceState) {
        let space = Self.heroSpace
        for (isLow, isLowPowerMode) in [(false, false), (true, false), (false, true)] {
            let headline = voice.headline(Self.snapshot(state), isLow: isLow, isLowPowerMode: isLowPowerMode)
            #expect(width(headline, 15, .semibold) <= space, "\(headline)")
            let summary = String(voice.summary(Self.snapshot(state), isLow: isLow).characters)
            #expect(width(summary, 12, .semibold) <= space * (state == .holding || state == .full ? 2 : 1), "\(summary)")
        }
    }

    @Test(arguments: [Reading.Kind.maximumCapacity, .cycleCount, .system, .temperature, .charger, .battery])
    func labelsFit(kind: Reading.Kind) {
        let space = (BrandTheme.Size.panel.width - 4 * BrandTheme.Space.xs - BrandTheme.Space.m) / 2
        #expect(width(voice.label(kind), 11, .medium) <= space)
    }

    @Test(arguments: events, states)
    func popUpFits(event: PowerEvent, state: PowerSourceState) throws {
        let snapshot = Self.snapshot(state), title = voice.title(event)
        let number = event == .overheating ? nil : "\(event.level ?? snapshot.level)%"
        var space = BrandTheme.Size.popUp.width - 4 * BrandTheme.Space.s - BrandTheme.Size.popUpRing
        if let number, !title.contains(number) {
            let font = try #require(Neon.font(size: 22, weight: 600)) as NSFont
            space -= (number as NSString).size(withAttributes: [.font: font]).width + BrandTheme.Space.s
        }
        #expect(width(title, 15, .semibold) <= space, "\(title)")
        for quip in 0..<(event.level == nil ? 1 : Voice.warnings.count) {
            let message = String(Voice(quip: quip).message(event, snapshot).characters)
            #expect(width(message, 11, .semibold) <= space, "\(message)")
        }
    }

    @Test func lowBatteryNeverRepeatsYesterdaysJoke() {
        func joke(_ quip: Int, at level: Int) -> AttributedString { Voice(quip: quip).message(.low(level), nil) }
        for quip in 0..<30 {
            #expect(joke(quip, at: 20) != joke(quip + 1, at: 20))
            #expect(joke(quip, at: 5) != joke(quip + 1, at: 5))
        }
        #expect(Set(Voice.warnings + Voice.lastWords).count == Voice.warnings.count + Voice.lastWords.count)
    }

    @Test func seriousIsSerious() {
        let mouse = BluetoothDeviceBattery(id: "m", name: "Magic Mouse", kind: .mouse, main: 14)
        #expect(Voice.serious.title(.low(19)) == "19% Remaining")
        #expect(Voice.serious.label(.cycleCount) == "Cycle Count")
        #expect(Voice.serious.summary(mouse, isLow: true).isEmpty)
        #expect(voice.summary(mouse, isLow: true) == "Needs a belly-up nap soon.")
        #expect(voice.summary(mouse, isLow: false).isEmpty)
    }

    @Test func unevenEarbuds() {
        var pods = BluetoothDeviceBattery(id: "p", name: "AirPods Pro", kind: .headphones, left: 72, right: 80, chargingCase: 41)
        #expect(voice.summary(pods, isLow: false) == "L 72%\u{2009}·\u{2009}R 80%\u{2009}·\u{2009}Case 41%")
        #expect(Voice.serious.summary(pods, isLow: false) == "Left 72% · Right 80% · Case 41%")
        pods.left = 50
        let summary = voice.summary(pods, isLow: false)
        #expect(summary.hasSuffix("\nRighty’s showing off."))
        #expect(width(summary, 12, .medium) <= Self.heroSpace)
    }
}
