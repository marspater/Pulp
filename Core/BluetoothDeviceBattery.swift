import Foundation

nonisolated struct BluetoothDeviceBattery: Sendable, Equatable, Identifiable {
    enum Kind: Sendable { case headphones, earbuds, mouse, keyboard, trackpad, gamepad, speaker, other }

    var id: String
    var name: String
    var kind: Kind = .other
    var main: Int?
    var left: Int?
    var right: Int?
    var chargingCase: Int?

    /// The number worth worrying about. The case doesn't count: it isn't in your ears.
    var level: Int? { [main, left, right].compactMap(\.self).min() ?? chargingCase }
}

nonisolated extension BluetoothDeviceBattery {
    /// Some firmware reports 0 for "don't know". A device that can say so is not at 0%.
    /// GATT has no such firmware excuse, see `roster`.
    static func validLevel(_ value: Int?) -> Int? { value.flatMap { (1...100).contains($0) ? $0 : nil } }

    /// Magic Keyboard, Mouse and Trackpad, from `AppleDeviceManagementHIDEventService`.
    init?(hidService properties: [String: Any]) {
        guard let level = Self.validLevel(properties.int("BatteryPercent")),
              let name = properties["Product"] as? String
        else { return nil }
        let address = properties["DeviceAddress"] as? String ?? properties["SerialNumber"] as? String
        self.init(id: Self.normalizedID(address ?? name), name: name, kind: Kind(name: name), main: level)
    }

    /// AirPods and Beats, from `system_profiler SPBluetoothDataType -json`.
    static func devices(profilerJSON data: Data) -> [Self] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let controllers = root["SPBluetoothDataType"] as? [[String: Any]]
        else { return [] }
        let connected = controllers.flatMap { $0["device_connected"] as? [[String: Any]] ?? [] }.flatMap(\.self)
        return connected.compactMap { name, value in
            guard let properties = value as? [String: Any], let address = properties["device_address"] as? String
            else { return nil }
            // Written as "64%".
            func level(_ part: String) -> Int? {
                validLevel((properties["device_batteryLevel" + part] as? String).flatMap { Int($0.filter(\.isNumber)) })
            }
            return Self(id: normalizedID(address), name: name, main: level("Main"), left: level("Left"),
                        right: level("Right"), chargingCase: level("Case"))
        }
    }

    /// IOBluetooth writes `aa-bb-cc`, the registry `AA:BB:CC`.
    static func normalizedID(_ address: String) -> String {
        address.lowercased().replacing(":", with: "-")
    }

    /// Combines all sources into one list of connected devices.
    /// `connected` decides who is on the list, so a device disappears as soon as it disconnects.
    /// `gatt` lists every Low Energy peripheral, read or not. CoreBluetooth hides hardware addresses, so the name is
    /// all that links one to a device, and only a name nobody else wears counts: no battery beats a stranger's.
    static func roster(
        connected: [Self], profiler: [Self], hid: [Self], gatt: [(name: String, level: Int?)]
    ) -> [Self] {
        let registry = Dictionary(hid.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let profiled = Dictionary(profiler.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let namesakes = Dictionary(grouping: connected.map(\.name)) { $0 }
        let peripherals = Dictionary(grouping: gatt, by: \.name)
        func gattLevel(_ name: String) -> Int? {
            guard namesakes[name]?.count == 1, let found = peripherals[name], found.count == 1,
                  let level = found[0].level
            else { return nil }
            // Battery Level (0x2A19) is 0...100, and here 0 really means empty.
            return (0...100).contains(level) ? level : nil
        }
        var result = connected.map { device in
            var device = device
            if let levels = profiled[device.id] {
                (device.main, device.left, device.right, device.chargingCase)
                    = (levels.main, levels.left, levels.right, levels.chargingCase)
            }
            // What a device says itself is newer than the report. Earbuds only talk to the report.
            if device.left == nil, device.right == nil {
                device.main = registry[device.id]?.main ?? gattLevel(device.name) ?? device.main
            }
            if device.kind == .other { device.kind = registry[device.id]?.kind ?? Kind(name: device.name) }
            return device
        }
        // A Magic accessory on a USB cable is in the registry but not connected over Bluetooth.
        var known = Set(result.map(\.id))
        result += hid.filter { known.insert($0.id).inserted }
        return result.sorted { ($0.level ?? 101, $0.name) < ($1.level ?? 101, $1.name) }
    }
}

nonisolated extension BluetoothDeviceBattery.Kind {
    init(name: String) {
        let name = name.lowercased()
        self = if name.contains("airpods max") { .headphones }
        else if name.contains("airpods") || name.contains("buds") { .earbuds }
        else if name.contains("trackpad") { .trackpad }
        else if name.contains("mouse") { .mouse }
        else if name.contains("keyboard") { .keyboard }
        else if name.contains("controller") || name.contains("dualsense") { .gamepad }
        else { .other }
    }

    /// Bluetooth class of device. Low Energy devices report 0 for both.
    init(majorClass: UInt32, minorClass: UInt32) {
        self = switch majorClass {
        case 4: minorClass == 5 ? .speaker : .headphones
        case 5:
            // Bits 4-5 are keyboard and pointer, the low bits a subtype.
            switch (minorClass >> 4, minorClass & 0x0F) {
            case (0, 1), (0, 2): .gamepad
            case (1, _), (3, _): .keyboard
            case (2, _): .mouse
            default: .other
            }
        default: .other
        }
    }

    var symbol: String {
        switch self {
        case .headphones: "headphones"
        case .earbuds: "airpods.pro"
        case .mouse: "magicmouse.fill"
        case .keyboard: "keyboard.fill"
        case .trackpad: "rectangle.and.hand.point.up.left.fill"
        case .gamepad: "gamecontroller.fill"
        case .speaker: "hifispeaker.fill"
        case .other: "dot.radiowaves.left.and.right"
        }
    }
}
