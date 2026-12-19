import Foundation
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
            profiler: [], hid: [Device(id: "k", name: "Magic Keyboard", kind: .keyboard, main: 90)],
            gatt: [("Gaming Mouse", 55), ("Desk Keyboard", 1)]
        )
        #expect(roster.map(\.id) == ["m", "k"])
        #expect(roster.map(\.level) == [55, 90])
        #expect(roster.map(\.kind) == [.mouse, .keyboard])
    }

    @Test func airPodsLevelsComeFromTheSystemReport() {
        let json = """
        {"SPBluetoothDataType": [{
            "device_connected": [
                {"AirPods": {"device_address": "AA:BB:CC:00:11:22", "device_batteryLevelLeft": "72%",
                             "device_batteryLevelRight": "80%", "device_batteryLevelCase": "0%"}},
                {"Mouse": {"device_address": "AA:BB:CC:00:11:33"}}, {"Broken": "text"}],
            "device_not_connected": [{"Old": {"device_address": "AA:BB:CC:00:11:44", "device_batteryLevelMain": "5%"}}]
        }]}
        """
        let reported = Device.devices(profilerJSON: Data(json.utf8))
        #expect(reported.map(\.id).sorted() == ["aa-bb-cc-00-11-22", "aa-bb-cc-00-11-33"])
        let roster = Device.roster(
            connected: [Device(id: "aa-bb-cc-00-11-22", name: "My AirPods", kind: .earbuds)],
            profiler: reported, hid: [], gatt: [])
        #expect(roster == [Device(id: "aa-bb-cc-00-11-22", name: "My AirPods", kind: .earbuds, left: 72, right: 80)])
        #expect(Device.devices(profilerJSON: Data("nonsense".utf8)).isEmpty)
    }

    /// Nobody promised that the report stays the way it is. A strange level may disappear, but never the device.
    @Test(arguments: ["72", "null", #""""#, #""Full""#, #""101%""#, #"["72%"]"#])
    func strangeLevelsInTheReportAreIgnored(level: String) {
        let json = """
        {"SPBluetoothDataType": [{"device_connected": [
            {"AirPods": {"device_address": "AA:BB:CC:00:11:22", "device_batteryLevelLeft": \(level), "device_batteryLevelRight": "80%"}},
            {"Nameless": {"device_batteryLevelMain": "50%"}}]}, {"device_connected": "none"}, {}]}
        """
        #expect(Device.devices(profilerJSON: Data(json.utf8)) == [Device(id: "aa-bb-cc-00-11-22", name: "AirPods", right: 80)])
    }

    @Test func liveLevelsBeatAnOldReport() {
        let old = [Device(id: "m", name: "Magic Mouse", main: 60), Device(id: "g", name: "Gaming Mouse", main: 60),
                   Device(id: "s", name: "Speaker", main: 60)]
        let roster = Device.roster(
            connected: old.map { Device(id: $0.id, name: $0.name) }, profiler: old,
            hid: [Device(id: "m", name: "Magic Mouse", main: 8)], gatt: [("Gaming Mouse", 12)])
        #expect(roster.map(\.level) == [8, 12, 60])
    }

    @Test func disconnectedDevicesLeaveTheRoster() {
        let gatt: [(name: String, level: Int?)] = [("Gaming Mouse", 55)]
        let mouse = Device(id: "m", name: "Gaming Mouse")
        #expect(Device.roster(connected: [mouse], profiler: [], hid: [], gatt: gatt).count == 1)
        #expect(Device.roster(connected: [], profiler: [], hid: [], gatt: gatt).isEmpty)
    }

    @Test func anAccessoryTheRegistryListsTwiceGetsOneRow() {
        let keyboard = Device(id: "k", name: "Keyboard", main: 40)
        #expect(Device.roster(connected: [], profiler: [], hid: [keyboard, keyboard], gatt: []) == [keyboard])
    }

    @Test func deviceWithoutBatteryIsListedLast() {
        let roster = Device.roster(
            connected: [Device(id: "s", name: "Speaker"), Device(id: "a", name: "AirPods", left: 100)],
            profiler: [], hid: [], gatt: [("Speaker", nil)])
        #expect(roster.map(\.id) == ["a", "s"])
        #expect(roster.last?.level == nil)
    }

    /// Battery Level 0 is a flat battery, not a shrug. Anything past 100 is still nonsense.
    @Test(arguments: [(0, 0), (100, 100), (101, nil), (255, nil)] as [(Int, Int?)])
    func gattLevelsRunFromEmptyToFull(reading: Int, expected: Int?) {
        let roster = Device.roster(connected: [Device(id: "m", name: "Mouse")], profiler: [], hid: [],
                                   gatt: [("Mouse", reading)])
        #expect(roster.first?.level == expected)
    }

    @Test func gattLevelNeedsANameNobodyElseHas() {
        let twins = [Device(id: "a", name: "Mouse"), Device(id: "b", name: "Mouse")]
        #expect(Device.roster(connected: twins, profiler: [], hid: [], gatt: [("Mouse", 40)])
            .map(\.level) == [nil, nil])
        let mouse = [Device(id: "a", name: "Mouse")]
        #expect(Device.roster(connected: mouse, profiler: [], hid: [], gatt: [("Mouse", 40), ("Mouse", nil)])
            .first?.level == nil)
        #expect(Device.roster(connected: mouse, profiler: [], hid: [], gatt: [("Mouse", 40), ("Keyboard", 70)])
            .first?.level == 40)
    }

    @Test(arguments: [
        (UInt32(5), UInt32(0x20), Device.Kind.mouse), (5, 0x10, .keyboard), (5, 0x02, .gamepad),
        (4, 6, .headphones), (4, 5, .speaker), (0, 0, .other),
    ]) func deviceClass(major: UInt32, minor: UInt32, expected: Device.Kind) {
        #expect(Device.Kind(majorClass: major, minorClass: minor) == expected)
    }
}
