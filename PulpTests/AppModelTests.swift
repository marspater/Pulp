import Foundation
import Testing

@MainActor
struct AppModelTests {
    private let model: AppModel

    init() throws { model = AppModel(settings: AppSettings(defaults: try .empty())) }

    private func mouse(_ level: Int?) -> BluetoothDeviceBattery { .init(id: "mouse", name: "Magic Mouse", kind: .mouse, main: level) }

    @Test func everyLowWarningMovesOnToTheNextJoke() {
        var events: [PowerEvent] = []
        model.onEvent = { events.append($0) }
        for level in [21, 20, 19, 10] { model.apply(BatterySnapshot(level: level, state: .discharging)) }
        model.apply(BatterySnapshot(level: 10, state: .charging))

        #expect(events == [.low(20), .low(10), .pluggedIn])
        #expect(model.settings.quip == 2)
        // The counter is what makes the same event animate twice.
        #expect(model.lastEvent?.count == 3)
        #expect(model.snapshot == BatterySnapshot(level: 10, state: .charging))
    }

    @Test func rulesApplyFromTheNextReading() {
        model.apply(BatterySnapshot(level: 45, state: .discharging))
        model.settings.rules.low = 50
        model.apply(BatterySnapshot(level: 44, state: .discharging))
        #expect(model.lastEvent?.event == .low(44))
    }

    @Test func aDeviceThatLeavesHandsTheStageBackToTheMac() {
        model.apply([mouse(80)])
        model.selectedDeviceID = "mouse"
        #expect(model.selectedDevice == mouse(80))

        model.apply([mouse(79)])
        #expect(model.selectedDevice == mouse(79))

        model.apply([])
        #expect(model.selectedDeviceID == nil)
    }

    /// A battery app that keeps looking at the battery is how batteries get low.
    @Test(.timeLimit(.minutes(1))) func closingThePanelEndsTheRefresh() async throws {
        let panel = Task { await model.refreshWhileVisible() }
        // Long enough to be in the middle of the three seconds between two readings.
        try await Task.sleep(for: .milliseconds(200))
        let start = ContinuousClock.now
        panel.cancel()
        await panel.value
        #expect(ContinuousClock.now - start < .seconds(1))
    }

    @Test func theFruitBelongsToWhateverIsSelected() {
        #expect(model.flavor == .tangerine)

        model.apply(BatterySnapshot(level: 8, state: .charging))
        #expect(model.flavor == .lime)
        // What the pop-up starts from when power arrives.
        #expect(model.batteryFlavor == .grapefruit)

        model.apply([mouse(12)])
        model.selectedDeviceID = "mouse"
        #expect(model.flavor == .grapefruit)
        // A device that keeps its level to itself has no colour to offer, and doesn't borrow the charging Mac's.
        model.apply([mouse(nil)])
        #expect(model.flavor == .tangerine)
    }
}
