import AppKit
import SwiftUI

/// Words, sounds and colours for each event.
extension PowerEvent {
    func title(_ snapshot: BatterySnapshot?) -> String {
        switch self {
        case .pluggedIn: String(localized: "Charging...")
        case .unplugged: String(localized: "Charger Removed")
        case .low(let level), .chargeLimit(let level): String(localized: "\(level)% Remaining")
        case .full: String(localized: "Charging Complete")
        case .overheating: String(localized: "Overheating")
        case .deviceLow(let name, _): name
        }
    }

    /// Plug events read the live snapshot, because macOS needs a moment to estimate the time after a change.
    func message(_ snapshot: BatterySnapshot?) -> AttributedString {
        switch self {
        case .pluggedIn, .unplugged: snapshot?.summary ?? AttributedString(localized: "Calculating...")
        case .low: AttributedString(localized: "Time to grab the cable!")
        case .chargeLimit: AttributedString(localized: "Consider unplugging to preserve battery health.")
        case .full: AttributedString(localized: "Your battery is fully charged.")
        case .overheating: AttributedString(localized: "High temperatures can deplete your battery more quickly and cause long-term damage.")
        case .deviceLow(_, let level): AttributedString(localized: "\(level)% Remaining")
        }
    }

    /// Plugging in and out is something you just did. Only the rest is worth keeping in Notification Center.
    var isNotable: Bool { self != .pluggedIn && self != .unplugged }

    var identifier: String {
        switch self {
        case .pluggedIn: "pluggedIn"
        case .unplugged: "unplugged"
        case .low: "low"
        case .chargeLimit: "chargeLimit"
        case .full: "full"
        case .overheating: "overheating"
        case .deviceLow(let name, _): "device-\(name)"
        }
    }

    func playSound() {
        let name = switch self {
        case .pluggedIn: "Pop"
        case .unplugged: "Tink"
        case .full, .chargeLimit: "Glass"
        case .low, .overheating, .deviceLow: "Submarine"
        }
        NSSound(named: name)?.play()
    }
}

extension BatterySnapshot {
    /// One line about time, in the words the translations already have.
    var summary: AttributedString {
        switch state {
        case .full: return AttributedString(localized: "Your battery is fully charged.")
        case .holding: return AttributedString(localized: "Holding at \(level)% to protect the battery.")
        case .charging:
            guard let minutesRemaining else { return AttributedString(localized: "Calculating...") }
            let time = Date.now.addingTimeInterval(Double(minutesRemaining) * 60).formatted(date: .omitted, time: .shortened)
            return AttributedString(localized: "Fully charged at **\(time)**.")
        case .discharging:
            guard let minutesRemaining else { return AttributedString(localized: "Calculating...") }
            let time = Duration.seconds(minutesRemaining * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
            return AttributedString(localized: "**\(time)** until empty")
        }
    }

    var headline: LocalizedStringResource {
        switch state {
        case .discharging: "On Battery"
        case .charging: "Charging..."
        case .holding: "Not Charging"
        case .full: "Charging Complete"
        }
    }
}
