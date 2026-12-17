import Testing

struct BluetoothDeviceBatteryTests {
    typealias Device = BluetoothDeviceBattery

    @Test func magicKeyboard() throws {
        let device = try #require(Device(hidService: [
            "BatteryPercent": 64, "Product": "Magic Keyboard", "DeviceAddress": "AA:BB:CC:00:11:22",
        ]))
        #expect(device == Device(id: "aa-bb-cc-00-11-22", name: "Magic Keyboard", kind: .keyboard, main: 64))
    }

    @Test func internalKeyboardAndBrokenServicesAreIgnored() {
        #expect(Device(hidService: ["Product": "Apple Internal Keyboard / Trackpad"]) == nil)
        #expect(Device(hidService: ["BatteryPercent": 0, "Product": "Magic Mouse"]) == nil)
        #expect(Device(hidService: ["BatteryPercent": "64", "Product": "Magic Mouse"]) == nil)
        #expect(Device(hidService: [:]) == nil)
    }

    @Test func lowestEarbudWinsAndCaseIsOnlyAFallback() {
        #expect(Device(id: "a", name: "AirPods", left: 80, right: 35, chargingCase: 10).level == 35)
        #expect(Device(id: "a", name: "AirPods", chargingCase: 10).level == 10)
        #expect(Device(id: "a", name: "AirPods").level == nil)
    }

    @Test func rosterFillsLevelsFromRegistryThenGATT() {
        let roster = Device.roster(
            connected: [Device(id: "m", name: "Gaming Mouse"), Device(id: "k", name: "Desk Keyboard")],
            hid: [Device(id: "k", name: "Magic Keyboard", kind: .keyboard, main: 90)],
            gatt: ["Gaming Mouse": 55, "Desk Keyboard": 1]
        )
        #expect(roster.map(\.id) == ["m", "k"])
        #expect(roster.map(\.level) == [55, 90])
        #expect(roster.map(\.kind) == [.mouse, .keyboard])
    }

    @Test func disconnectedDevicesLeaveTheRoster() {
        let gatt = ["Gaming Mouse": 55]
        let mouse = Device(id: "m", name: "Gaming Mouse")
        #expect(Device.roster(connected: [mouse], hid: [], gatt: gatt).count == 1)
        #expect(Device.roster(connected: [], hid: [], gatt: gatt).isEmpty)
    }

    @Test func deviceWithoutBatteryIsListedLast() {
        let roster = Device.roster(
            connected: [Device(id: "s", name: "Speaker"), Device(id: "a", name: "AirPods", left: 100)],
            hid: [], gatt: ["Speaker": 0])
        #expect(roster.map(\.id) == ["a", "s"])
        #expect(roster.last?.level == nil)
    }

    @Test(arguments: [
        (UInt32(5), UInt32(0x20), Device.Kind.mouse), (5, 0x10, .keyboard), (5, 0x02, .gamepad),
        (4, 6, .headphones), (4, 5, .speaker), (0, 0, .other),
    ]) func deviceClass(major: UInt32, minor: UInt32, expected: Device.Kind) {
        #expect(Device.Kind(majorClass: major, minorClass: minor) == expected)
    }
}
