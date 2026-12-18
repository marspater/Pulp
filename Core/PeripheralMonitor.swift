import CoreBluetooth
import Foundation
import IOBluetooth

/// Batteries of connected Bluetooth devices.
///
/// On the main actor because IOBluetooth is not thread-safe. Its notifications arrive on a private background queue.
/// Creating one makes macOS ask for Bluetooth access.
final class PeripheralMonitor: NSObject {
    private static let batteryService = CBUUID(string: "180F")
    private static let batteryLevel = CBUUID(string: "2A19")

    private let onChange: ([BluetoothDeviceBattery]) -> Void
    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var gattLevels: [UUID: Int] = [:]
    private var profiled: [BluetoothDeviceBattery] = []
    private var connectObserver: IOBluetoothUserNotification?
    private var disconnectObservers: [String: IOBluetoothUserNotification] = [:]
    private var slowRefresh: Task<Void, Never>?
    private var reportLookup: Task<Void, Never>?

    init(onChange: @escaping ([BluetoothDeviceBattery]) -> Void) {
        self.onChange = onChange
        super.init()
        central = CBCentralManager(delegate: self, queue: .main, options: [CBCentralManagerOptionShowPowerAlertKey: false])
        // AirPods and Magic accessories don't announce battery changes, so look again every ten minutes,
        // and only while something is connected. The wide tolerance lets macOS batch the wake-up.
        slowRefresh = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(600), tolerance: .seconds(180))
                guard let self else { return }
                if !disconnectObservers.isEmpty { refresh() }
            }
        }
    }

    func stop() {
        slowRefresh?.cancel()
        connectObserver?.unregister()
        disconnectObservers.values.forEach { $0.unregister() }
        disconnectObservers = [:]
        peripherals.values.forEach { central?.cancelPeripheralConnection($0) }
        peripherals = [:]
        central = nil
    }

    /// Reads everything again, including devices that don't announce changes.
    func refresh() {
        for peripheral in peripherals.values where peripheral.state == .connected {
            let levels = (peripheral.services ?? []).flatMap { $0.characteristics ?? [] }
                .filter { $0.uuid == Self.batteryLevel }
            // Nothing found yet means that discovery failed, so this is also the retry.
            if levels.isEmpty { peripheral.discoverServices([Self.batteryService]) }
            for level in levels where !level.isNotifying { peripheral.readValue(for: level) }
        }
        update()
        // Only headphones need the report, so nothing is launched without them, and never two at once.
        guard reportLookup == nil, central?.state == .poweredOn, hasAudio(connectedDevices) else { return }
        reportLookup = Task {
            defer { reportLookup = nil }
            guard let report = await SystemProfiler.report("SPBluetoothDataType") else { return }
            profiled = BluetoothDeviceBattery.devices(profilerJSON: report)
            update()
        }
    }

    private var connectedDevices: [IOBluetoothDevice] {
        (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter { $0.isConnected() }
    }

    private func hasAudio(_ devices: [IOBluetoothDevice]) -> Bool {
        devices.contains { $0.deviceClassMajor == kBluetoothDeviceClassMajorAudio }
    }

    private func update() {
        // Stopped. A late callback must not touch the list of the next monitor.
        guard let central else { return }
        // IOBluetooth blocks the calling thread while macOS asks for access. CoreBluetooth doesn't, so it goes first,
        // and nothing here touches IOBluetooth until it reports that Bluetooth is on and allowed.
        guard central.state == .poweredOn else {
            // Switching Bluetooth off disconnects everyone at once.
            watchDisconnects(of: [])
            return onChange([])
        }
        if connectObserver == nil {
            connectObserver = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(deviceConnected))
        }
        let connected = connectedDevices
        // Without headphones, nobody renews the report. Yesterday's levels are history, not news.
        if !hasAudio(connected) { profiled = [] }
        watchDisconnects(of: connected)
        readBatteryServices(central)
        publish(connected)
    }

    /// One disconnect observer per connected device. The callback can't safely ask who left, so whoever isn't
    /// connected anymore loses theirs here.
    private func watchDisconnects(of connected: [IOBluetoothDevice]) {
        var gone = disconnectObservers
        for device in connected {
            let id = BluetoothDeviceBattery.normalizedID(device.addressString ?? "")
            if gone.removeValue(forKey: id) == nil, disconnectObservers[id] == nil {
                disconnectObservers[id] = device.register(
                    forDisconnectNotification: self, selector: #selector(deviceDisconnected))
            }
        }
        for (id, observer) in gone {
            observer.unregister()
            disconnectObservers[id] = nil
        }
    }

    private func publish(_ connected: [IOBluetoothDevice]) {
        onChange(BluetoothDeviceBattery.roster(
            connected: connected.map(BluetoothDeviceBattery.init(device:)),
            profiler: profiled,
            hid: IORegistry.properties(ofClass: "AppleDeviceManagementHIDEventService")
                .compactMap(BluetoothDeviceBattery.init(hidService:)),
            gatt: peripherals.compactMap { id, peripheral in peripheral.name.map { ($0, gattLevels[id]) } }
        ))
    }

    @objc private nonisolated func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        Task { @MainActor in
            // Right after connecting, the battery level isn't there yet.
            try? await Task.sleep(for: .seconds(3))
            refresh()
        }
    }

    /// Runs on IOBluetooth's own queue, so `device` stays untouched. Only the observer's identity crosses over.
    @objc private nonisolated func deviceDisconnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        let fired = ObjectIdentifier(notification)
        Task { @MainActor in
            // A device that still looks connected, or is already back, gets a fresh observer from `update()`.
            if let id = disconnectObservers.first(where: { ObjectIdentifier($0.value) == fired })?.key {
                disconnectObservers.removeValue(forKey: id)?.unregister()
            }
            update()
        }
    }

    /// Third-party Low Energy devices: the standard Battery Service, which also pushes changes.
    private func readBatteryServices(_ central: CBCentralManager) {
        for peripheral in central.retrieveConnectedPeripherals(withServices: [Self.batteryService])
        where peripherals[peripheral.identifier] == nil {
            peripherals[peripheral.identifier] = peripheral
            peripheral.delegate = self
            central.connect(peripheral)
        }
    }
}

extension PeripheralMonitor: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn {
            peripherals = [:]
            gattLevels = [:]
        }
        refresh()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.batteryService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        forget(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        forget(peripheral)
        update()
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        peripheral.services?.forEach { peripheral.discoverCharacteristics([Self.batteryLevel], for: $0) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.batteryLevel {
            peripheral.readValue(for: characteristic)
            if characteristic.properties.contains(.notify) { peripheral.setNotifyValue(true, for: characteristic) }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard let byte = characteristic.value?.first, gattLevels[peripheral.identifier] != Int(byte) else { return }
        gattLevels[peripheral.identifier] = Int(byte)
        update()
    }

    private func forget(_ peripheral: CBPeripheral) {
        peripherals[peripheral.identifier] = nil
        gattLevels[peripheral.identifier] = nil
    }
}

private extension BluetoothDeviceBattery {
    init(device: IOBluetoothDevice) {
        let name = device.name ?? String(localized: "Bluetooth Device")
        let named = Kind(name: name)
        self.init(
            id: Self.normalizedID(device.addressString ?? name),
            name: name,
            kind: named == .other ? Kind(majorClass: device.deviceClassMajor, minorClass: device.deviceClassMinor) : named
        )
    }
}
