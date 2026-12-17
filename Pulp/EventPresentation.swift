import AppKit

/// Sounds and notifications for each event. The words are in `Voice`.
extension PowerEvent {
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
        case .deviceLow(let name, _, _): "device-\(name)"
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
