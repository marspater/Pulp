import Foundation

/// Every word that the panel, the pop-up and the notifications say about a battery, in two voices.
/// The groovy one is only in English. Puns don't survive translation, and neither do translators.
nonisolated struct Voice: Equatable {
    static let serious = Voice(isSerious: true)
    /// In any other language, everyone gets the translated words. Half a sentence in each isn't a joke, it's an accident.
    static let hasJokes = Bundle.main.preferredLocalizations.first == "en"

    /// "Keep It Serious" in Settings: the words macOS would use.
    var isSerious = false
    /// Counts low battery warnings, so that each one gets the next joke. Not random: random repeats itself,
    /// and a joke that does that is a dad.
    var quip = 0

    // MARK: Panel

    func headline(_ snapshot: BatterySnapshot, isLow: Bool, isLowPowerMode: Bool) -> String {
        if isSerious {
            return switch snapshot.state {
            case .discharging: String(localized: "On Battery")
            case .charging: String(localized: "Charging…")
            case .holding: String(localized: "Not Charging")
            case .full: String(localized: "Charging Complete")
            }
        }
        return switch snapshot.state {
        case .discharging where isLow: "Running on Pulp"
        // The lemon next to it finishes the sentence.
        case .discharging where isLowPowerMode: "Easy Peasy"
        case .discharging: "Running Free"
        case .charging: "Sipping Watts"
        case .holding: "Taking Five"
        case .full: "Peak Ripeness"
        }
    }

    /// One line about time.
    func summary(_ snapshot: BatterySnapshot, isLow: Bool = false) -> AttributedString {
        if isSerious {
            switch snapshot.state {
            case .full: return AttributedString(localized: "Your battery is fully charged.")
            case .holding where !snapshot.isHeldByLimit: return AttributedString(localized: "The charger may be too weak.")
            // No number: on hold, the level may still be sinking towards the limit. The big one next to it keeps count.
            case .holding: return AttributedString(localized: "Charging is on hold to protect the battery.")
            case .charging:
                guard let time = snapshot.timeWhenFull else { return AttributedString(localized: "Calculating…") }
                return AttributedString(localized: "Fully charged at **\(time)**.")
            case .discharging:
                guard let time = snapshot.timeLeft(.wide) else { return AttributedString(localized: "Calculating…") }
                return AttributedString(localized: "**\(time)** until empty")
            }
        }
        return switch snapshot.state {
        case .full: "Nothing left to squeeze in."
        case .holding: snapshot.isHeldByLimit ? "Parked. It’s self-care." : "Parked. Weak wall tap?"
        case .charging: snapshot.timeWhenFull.map { groovy("Full pulp by **\($0)**") } ?? "Checking the vibes…"
        case .discharging:
            snapshot.timeLeft(.narrow).map { groovy("**\($0)** " + (isLow ? "till lights out" : "of juice left")) }
                ?? "Checking the vibes…"
        }
    }

    func label(_ kind: Reading.Kind) -> String {
        if isSerious {
            return switch kind {
            case .maximumCapacity: String(localized: "Maximum Capacity")
            case .cycleCount: String(localized: "Cycle Count")
            case .system: String(localized: "This Mac")
            case .temperature: String(localized: "Temperature")
            case .charger: String(localized: "Charger")
            case .battery: String(localized: "Battery")
            }
        }
        return switch kind {
        case .maximumCapacity: "Freshness"
        case .cycleCount: "Squeezes"
        case .system: "Thirst"
        case .temperature: "Toastiness"
        case .charger: "Wall Tap"
        case .battery: "Juice Flow"
        }
    }

    var details: String { isSerious ? String(localized: "Details") : "Under the Peel" }
    var settings: String { isSerious ? String(localized: "Settings…") : "Dial It In…" }
    var quit: String { isSerious ? String(localized: "Quit") : "Peace Out" }
    var noDevices: String { isSerious ? String(localized: "No connected devices.") : "No other fruit in the bowl." }

    /// What there is to say about a device besides its level.
    func summary(_ device: BluetoothDeviceBattery, isLow: Bool) -> String {
        guard device.level != nil else {
            return isSerious ? String(localized: "No Battery Information") : "Won’t say. Suspicious."
        }
        let parts = isSerious
            ? [device.left.map { String(localized: "Left \($0.percent)") }, device.right.map { String(localized: "Right \($0.percent)") },
               device.chargingCase.map { String(localized: "Case \($0.percent)") }]
            : [device.left.map { "L\u{2009}\($0.percent)" }, device.right.map { "R\u{2009}\($0.percent)" },
               device.chargingCase.map { "C\u{2009}\($0.percent)" }]
        // Thin spaces, so that it still fits on one line when everything is at 100%. Good news shouldn't wrap.
        // Where people write "100 %", that space has to breathe in too, or the line misses by 0.02 points.
        // Lines break between parts, never between a part's name and its number.
        var lines = [isSerious ? parts.compactMap { $0?.replacing(" ", with: "\u{A0}") }.joined(separator: "\u{A0}· ")
            : parts.compactMap(\.self).joined(separator: "\u{2009}·\u{2009}").replacing("\u{202F}", with: "\u{200A}")]
        if !isSerious {
            if isLow {
                lines.append(nudge(device.kind, name: device.name))
            } else if let left = device.left, let right = device.right, abs(left - right) >= 15 {
                lines.append("\(left > right ? "Lefty" : "Righty")’s showing off.")
            }
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: Menu Bar

    /// What VoiceOver hears on the icon. Plain in both voices: nobody should have to decode a pun by ear.
    static func spokenLevel(_ level: Int, isPluggedIn: Bool) -> String {
        isPluggedIn ? "\(level.percent), \(String(localized: "Plugged In"))" : level.percent
    }

    // MARK: Events

    func title(_ event: PowerEvent, _ snapshot: BatterySnapshot?) -> String {
        // Plugged in doesn't mean charging. At the limit, the cable is only visiting.
        if event == .pluggedIn, let snapshot, snapshot.state == .holding || snapshot.state == .full {
            return headline(snapshot, isLow: false, isLowPowerMode: false)
        }
        if isSerious {
            return switch event {
            case .pluggedIn: String(localized: "Charging…")
            case .unplugged: String(localized: "Charger Removed")
            case .low(let level): String(localized: "\(level.percent) Remaining")
            case .chargeLimit(let level): String(localized: "Charged to \(level.percent)")
            case .full: String(localized: "Charging Complete")
            case .overheating: String(localized: "Overheating")
            case .deviceLow(_, let name, _, _): name
            }
        }
        return switch event {
        case .pluggedIn: "Juice Incoming"
        case .unplugged: "Untethered"
        case .low(let level): level < 10 ? "Single Digits, Baby" : "\(level.percent) — Getting Pulpy"
        case .chargeLimit(let level): "\(level.percent) — Ripe Enough"
        case .full: "Fully Ripe"
        case .overheating: "Turning Into Marmalade"
        case .deviceLow(_, let name, _, _): name
        }
    }

    /// Plug events read the live snapshot, because macOS needs a moment to estimate the time after a change.
    func message(_ event: PowerEvent, _ snapshot: BatterySnapshot?) -> AttributedString {
        if isSerious {
            return switch event {
            case .pluggedIn, .unplugged: snapshot.map { summary($0) } ?? AttributedString(localized: "Calculating…")
            case .low: AttributedString(localized: "Connect your Mac to power.")
            case .chargeLimit: AttributedString(localized: "Consider unplugging to preserve battery health.")
            case .full: AttributedString(localized: "Your battery is fully charged.")
            case .overheating: AttributedString(localized: "High temperatures can deplete your battery more quickly and cause long-term damage.")
            case .deviceLow(_, _, _, let level): AttributedString(localized: "\(level.percent) Remaining")
            }
        }
        switch event {
        case .pluggedIn, .unplugged:
            guard let snapshot else { return "Doing the math…" }
            return switch snapshot.state {
            case .charging: snapshot.timeWhenFull.map { groovy("Topped off by **\($0)**") } ?? "Doing the math…"
            case .discharging: snapshot.timeLeft(.narrow).map { groovy("**\($0)** of freedom left") } ?? "Doing the math…"
            case .holding, .full: summary(snapshot)
            }
        case .low(let level):
            let quips = level < 10 ? Self.lastWords : Self.warnings
            return AttributedString(quips[quip % quips.count])
        case .chargeLimit: return "Unplug now and it’ll age gracefully."
        case .full: return "Unplug and go cause chaos."
        // The only one that must not need explaining.
        case .overheating: return "Your Mac is too hot. Give it some air."
        case .deviceLow(_, let name, let kind, _): return AttributedString(nudge(kind, name: name))
        }
    }

    static let warnings = [
        "Summon the cable, hero.",
        "What’s left is mostly seeds.",
        "The cable misses you. It told me.",
        // Not even a joke: two nails and a lemon make a battery.
        "A lemon and two nails could do better.",
        "Somewhere, a wall socket feels ignored.",
        "Vitamin C won’t fix this. A cable will.",
        "This is not a drill. It’s a juicer.",
        "You and the charger should talk.",
        "Bold of you to leave the cable behind.",
        "Squeeze faster or plug in.",
    ]

    static let lastWords = [
        "Plug it in or start praying.",
        "Save your work. Then your dignity.",
        "Any last words? Type fast.",
        "This is the part where you run.",
        "Tell the cable I loved it.",
    ]

    /// What a thirsty accessory deserves to hear.
    func nudge(_ kind: BluetoothDeviceBattery.Kind, name: String) -> String {
        switch kind {
        // Its charging port is on the belly. Somebody in Cupertino signed that off.
        case .mouse: name.contains("Magic Mouse") ? "Needs a belly-up nap." : "Almost out of squeak."
        case .headphones, .earbuds: "Going acoustic soon."
        case .keyboard: "Type your goodbyes."
        case .trackpad: "Losing its touch."
        case .gamepad: "Save your game."
        case .speaker: "Last song, people."
        case .other: "Could use a snack."
        }
    }

    private func groovy(_ markdown: String) -> AttributedString {
        (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}

nonisolated extension Int {
    /// "64%", or "64 %" in German and "%64" in Turkish. Never type the sign by hand, it has opinions.
    /// The space becomes a narrow one, as a typesetter would do it.
    var percent: String { formatted(.percent).replacing("\u{A0}", with: "\u{202F}") }
}

nonisolated extension PowerEvent {
    /// The level that set it off.
    var level: Int? {
        switch self {
        case .low(let level), .chargeLimit(let level), .deviceLow(_, _, _, let level): level
        case .pluggedIn, .unplugged, .full, .overheating: nil
        }
    }
}

private nonisolated extension BatterySnapshot {
    var timeWhenFull: String? {
        minutesRemaining.map {
            Date.now.addingTimeInterval(Double($0) * 60).formatted(date: .omitted, time: .shortened)
        }
    }

    func timeLeft(_ width: Duration.UnitsFormatStyle.UnitWidth) -> String? {
        minutesRemaining.map { Duration.seconds($0 * 60).formatted(.units(allowed: [.hours, .minutes], width: width)) }
    }
}
