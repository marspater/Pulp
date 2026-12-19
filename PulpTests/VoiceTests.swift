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
    nonisolated private static let kinds: [BluetoothDeviceBattery.Kind] = [
        .headphones, .earbuds, .mouse, .keyboard, .trackpad, .gamepad, .speaker, .other,
    ]
    nonisolated private static let events: [PowerEvent] = [
        .pluggedIn, .unplugged, .low(20), .low(8), .chargeLimit(95), .full, .overheating,
    ] + kinds.map { .deviceLow(id: "d", name: $0 == .mouse ? "Magic Mouse" : "Device", kind: $0, level: 20) }

    /// Next to the big fruit.
    private static let heroSpace = BrandTheme.Size.panel.width - 4 * BrandTheme.Space.xs - BrandTheme.Size.heroRing - BrandTheme.Space.m

    /// Half the details, minus the gap between the halves.
    private static let labelSpace = (BrandTheme.Size.panel.width - 4 * BrandTheme.Space.xs - BrandTheme.Space.m) / 2

    /// `BrandTheme.Typeface`, at the sizes macOS gives its text styles: headline, detail and caption.
    private static let headline = NSFont.systemFont(ofSize: size(.title3), weight: .semibold)
    private static let detail = NSFont.monospacedDigitSystemFont(ofSize: size(.callout), weight: .medium)
    private static let caption = NSFont.monospacedDigitSystemFont(ofSize: size(.subheadline), weight: .medium)
    private static func size(_ style: NSFont.TextStyle) -> CGFloat { NSFont.preferredFont(forTextStyle: style).pointSize }

    private func width(_ text: String, _ font: NSFont) -> CGFloat {
        text.split(separator: "\n").map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
    }

    /// What a pop-up leaves for words, next to its fruit and, unless the title says it already, the number.
    private func popUpSpace(title: String, number: String?) throws -> CGFloat {
        var space = BrandTheme.Size.popUp.width - 4 * BrandTheme.Space.s - BrandTheme.Size.popUpRing
        if let number, !title.contains(number) {
            let font = try #require(Neon.font(size: 22, weight: 600)) as NSFont
            // Where people write "8 %", that space isn't from Neon, see `Number`.
            let digits = number.filter { $0 != "\u{202F}" } as NSString, gap = number.filter { $0 == "\u{202F}" }
            space -= digits.size(withAttributes: [.font: font]).width + width(gap, .systemFont(ofSize: 22))
                + BrandTheme.Space.s
        }
        return space
    }

    @Test(arguments: states)
    func panelFits(state: PowerSourceState) {
        let space = Self.heroSpace
        for (isLow, isLowPowerMode) in [(false, false), (true, false), (false, true)] {
            let headline = voice.headline(Self.snapshot(state), isLow: isLow, isLowPowerMode: isLowPowerMode)
            #expect(width(headline, Self.headline) <= space, "\(headline)")
            let summary = String(voice.summary(Self.snapshot(state), isLow: isLow).characters)
            #expect(width(summary, Self.detail) <= space * (state == .holding || state == .full ? 2 : 1), "\(summary)")
        }
    }

    @Test(arguments: [Reading.Kind.maximumCapacity, .cycleCount, .system, .temperature, .charger, .battery])
    func labelsFit(kind: Reading.Kind) {
        #expect(width(voice.label(kind), Self.caption) <= Self.labelSpace)
    }

    @Test(arguments: events, states)
    func popUpFits(event: PowerEvent, state: PowerSourceState) throws {
        let snapshot = Self.snapshot(state), title = voice.title(event, snapshot)
        let number = event == .overheating ? nil : (event.level ?? snapshot.level).percent
        let space = try popUpSpace(title: title, number: number)
        #expect(width(title, Self.headline) <= space, "\(title)")
        for quip in 0..<(event.level == nil ? 1 : Voice.warnings.count) {
            let message = String(Voice(quip: quip).message(event, snapshot).characters)
            #expect(width(message, Self.caption) <= space, "\(message)")
        }
    }

    /// Ukrainian takes more letters for the same news. What gets one line has to fit on it in that language too.
    @Test func ukrainianFits() throws {
        let catalog = try JSONSerialization.jsonObject(
            with: Data(contentsOf: DesignRulesTests.root.appending(path: "Pulp/Localizable.xcstrings"))) as? [String: Any]
        func uk(_ key: String) throws -> String {
            let entry = (catalog?["strings"] as? [String: Any])?[key] as? [String: Any]
            let ukrainian = (entry?["localizations"] as? [String: Any])?["uk"] as? [String: Any]
            let unit = ukrainian?["stringUnit"] as? [String: Any]
            return try #require(unit?["value"] as? String, "\(key)")
        }
        let full = 100.formatted(.percent.locale(Locale(identifier: "uk"))).replacing("\u{A0}", with: "\u{202F}")
        for key in ["On Battery", "Charging…", "Not Charging", "Charging Complete", "No Battery"] {
            #expect(try width(uk(key), Self.headline) <= Self.heroSpace, "\(key)")
        }
        for key in ["Maximum Capacity", "Cycle Count", "This Mac", "Temperature", "Charger", "Battery"] {
            #expect(try width(uk(key), Self.caption) <= Self.labelSpace, "\(key)")
        }
        for title in try ["Charging…", "Charger Removed", "Not Charging", "Charging Complete"].map(uk)
            + [uk("%@ Remaining"), uk("Charged to %@")].map({ $0.replacing("%@", with: full) }) {
            #expect(try width(title, Self.headline) <= popUpSpace(title: title, number: full), "\(title)")
        }
        #expect(try width(uk("Overheating"), Self.headline) <= popUpSpace(title: "", number: nil))
    }

    @Test func pluggedInOnlyClaimsWhatIsTrue() {
        func says(_ level: Int, _ state: PowerSourceState, _ voice: Voice) -> [String] {
            let snapshot = BatterySnapshot(level: level, state: state)
            return [voice.title(.pluggedIn, snapshot), String(voice.message(.pluggedIn, snapshot).characters)]
        }
        #expect(says(47, .charging, .serious) == ["Charging…", "Calculating…"])
        #expect(says(80, .holding, .serious) == ["Not Charging", "Charging is on hold to protect the battery."])
        #expect(says(47, .holding, .serious) == ["Not Charging", "The charger may be too weak."])
        #expect(says(100, .full, .serious) == ["Charging Complete", "Your battery is fully charged."])
        #expect(says(47, .holding, voice) == ["Taking Five", "Parked. Weak wall tap?"])
        #expect(Voice.serious.title(.pluggedIn, nil) == "Charging…")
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
        #expect(Voice.serious.title(.low(19), nil) == "\(19.percent) Remaining")
        #expect(Voice.serious.title(.chargeLimit(80), nil) == "Charged to \(80.percent)")
        #expect(Voice.serious.label(.cycleCount) == "Cycle Count")
        #expect(Voice.serious.summary(mouse, isLow: true).isEmpty)
        #expect(voice.summary(mouse, isLow: true) == "Needs a belly-up nap.")
        #expect(voice.summary(mouse, isLow: false).isEmpty)
    }

    @Test(arguments: kinds)
    func devicesFit(kind: BluetoothDeviceBattery.Kind) {
        let name = kind == .mouse ? "Magic Mouse" : "Device"
        let silent = BluetoothDeviceBattery(id: "d", name: name, kind: kind)
        let full = BluetoothDeviceBattery(id: "d", name: name, kind: kind, left: 100, right: 100, chargingCase: 100)
        for (device, isLow) in [(silent, true), (full, false), (full, true)] {
            let summary = voice.summary(device, isLow: isLow)
            #expect(width(summary, Self.detail) <= Self.heroSpace, "\(summary)")
        }
    }

    @Test func unevenEarbuds() {
        var pods = BluetoothDeviceBattery(id: "p", name: "AirPods Pro", kind: .headphones, left: 72, right: 80, chargingCase: 41)
        let tight = [("L", 72), ("R", 80), ("C", 41)].map { "\($0)\u{2009}\($1.percent.replacing("\u{202F}", with: "\u{200A}"))" }
        #expect(voice.summary(pods, isLow: false) == tight.joined(separator: "\u{2009}·\u{2009}"))
        // Unbreakable inside a part, so a long line wraps between parts.
        let serious = ["Left\u{A0}\(72.percent)", "Right\u{A0}\(80.percent)", "Case\u{A0}\(41.percent)"]
        #expect(Voice.serious.summary(pods, isLow: false) == serious.joined(separator: "\u{A0}· "))
        pods.left = 50
        let summary = voice.summary(pods, isLow: false)
        #expect(summary.hasSuffix("\nRighty’s showing off."))
        #expect(width(summary, Self.detail) <= Self.heroSpace)
    }
}
