import CoreBluetooth
import SwiftUI

enum PanelAction { case settings, quit }

struct PanelView: View {
    let model: AppModel
    let presence: Presence
    let perform: (PanelAction) -> Void

    @Namespace private var glass

    var body: some View {
        // Separate pieces of glass that melt out of each other, the way Control Center does it.
        GlassEffectContainer(spacing: BrandTheme.Space.xs) {
            VStack(spacing: BrandTheme.Space.s) {
                if presence.isShown {
                    HeroCard(model: model, presence: presence)
                        .glassCard("hero", in: glass, juice: model.flavor.rind)
                        .transition(.juicy)
                    DevicesCard(model: model)
                        .glassCard("devices", in: glass)
                        .transition(.juicy)
                    footer
                        .transition(.juicy)
                }
            }
        }
        .frame(width: BrandTheme.Size.panel.width)
        .padding(BrandTheme.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await model.refreshWhileVisible() }
    }

    private var footer: some View {
        HStack {
            Button("Settings…", systemImage: "gearshape.fill") { perform(.settings) }
                .keyboardShortcut(",")
            Spacer()
            Button("Quit", systemImage: "power") { perform(.quit) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.glassCapsule)
    }
}

// MARK: - Hero

private struct HeroCard: View {
    let model: AppModel
    @Bindable var presence: Presence

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: BrandTheme.Space.m) {
                CitrusRing(level: level, flavor: model.flavor,
                           isCharging: model.selectedDevice == nil && model.snapshot?.state == .charging,
                           diameter: BrandTheme.Size.heroRing)
                    .reacts(model.lastEvent.flatMap { Reaction($0.event) }, trigger: model.lastEvent?.count ?? 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(level.map { "\($0)%" } ?? "–")
                        .font(BrandTheme.Typeface.hero)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(level ?? 0)))
                    headline
                        .font(BrandTheme.Typeface.title)
                    subtitle
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textSecondary)
                        .contentTransition(.numericText())
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(BrandTheme.Space.xs)
            .accessibilityElement(children: .combine)

            if model.selectedDevice == nil, let snapshot = model.snapshot {
                DisclosureRow(title: "Details", isExpanded: $presence.showsDetails)
                if presence.showsDetails {
                    DetailsGrid(snapshot: snapshot, health: model.health)
                        .padding(BrandTheme.Space.xs)
                        .transition(.opacity)
                }
            }
        }
        .animation(MotionTokens.pour, value: level)
        .animation(MotionTokens.morph, value: model.snapshot?.state)
        .animation(MotionTokens.morph, value: model.selectedDeviceID)
    }

    private var level: Int? {
        if let device = model.selectedDevice { device.level } else { model.snapshot?.level }
    }

    @ViewBuilder private var headline: some View {
        if let device = model.selectedDevice {
            Text(device.name).lineLimit(1)
        } else if let snapshot = model.snapshot {
            Text(snapshot.headline)
        } else {
            Text("No Battery")
        }
    }

    @ViewBuilder private var subtitle: some View {
        if let device = model.selectedDevice {
            if device.level == nil {
                Text("No Battery Information")
            } else if let parts = device.parts {
                Text(parts)
            }
        } else if let snapshot = model.snapshot {
            Text(snapshot.summary)
            if model.isLowPowerMode { Label("Low Power Mode", systemImage: "leaf.fill") }
        }
    }
}

private extension BluetoothDeviceBattery {
    var parts: String? {
        let parts = [
            left.map { String(localized: "Left \($0)%") },
            right.map { String(localized: "Right \($0)%") },
            chargingCase.map { String(localized: "Case \($0)%") },
        ].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct DetailsGrid: View {
    let snapshot: BatterySnapshot
    let health: BatteryHealth?

    var body: some View {
        let metrics = snapshot.metrics
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), alignment: .leading, spacing: BrandTheme.Space.s) {
            if let health {
                Metric(title: "Maximum Capacity", text: "\(health.maximumCapacity)%", value: Double(health.maximumCapacity))
            } else if let estimate = metrics.estimatedHealth {
                Metric(title: "Maximum Capacity", text: "≈ \(estimate)%", value: Double(estimate))
            }
            if let cycles = metrics.cycleCount { Metric(title: "Cycle Count", text: "\(cycles)", value: Double(cycles)) }
            if let watts = metrics.adapterWatts { Metric(title: "Charger", text: "\(watts) W", value: Double(watts)) }
            if let watts = metrics.batteryWatts { Metric(title: "Battery", text: Self.watts(watts, signed: true), value: watts) }
            if let watts = metrics.systemWatts { Metric(title: "This Mac", text: Self.watts(watts, signed: false), value: watts) }
            if let celsius = metrics.temperature {
                Metric(title: "Temperature", text: Measurement(value: celsius, unit: UnitTemperature.celsius)
                    .formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0)))),
                       value: celsius)
            }
        }
    }

    private static func watts(_ value: Double, signed: Bool) -> String {
        value.formatted(.number.precision(.fractionLength(1)).sign(strategy: signed ? .always(includingZero: false) : .automatic)) + " W"
    }
}

// MARK: - Devices

private struct DevicesCard: View {
    let model: AppModel
    @Namespace private var selection

    var body: some View {
        Group {
            if !model.settings.showsDevices {
                Button { model.settings.showsDevices = true } label: {
                    RowLabel(title: Text("Show Bluetooth Devices"), symbol: "dot.radiowaves.left.and.right") {}
                }
                .buttonStyle(.row)
            } else if model.devices.isEmpty {
                Notice(text: CBCentralManager.authorization == .denied
                    ? "Allow Bluetooth for Pulp in System Settings." : "No connected devices.")
            } else {
                list
            }
        }
        .animation(MotionTokens.morph, value: model.devices)
        .animation(MotionTokens.morph, value: model.selectedDeviceID)
        .animation(MotionTokens.morph, value: model.settings.showsDevices)
        .sensoryFeedback(.alignment, trigger: model.selectedDeviceID)
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: BrandTheme.Space.xxs) {
                if let snapshot = model.snapshot {
                    DeviceRow(
                        name: String(localized: "This Mac"), symbol: "macbook", level: snapshot.level,
                        flavor: Flavor(snapshot: snapshot, lowThreshold: model.settings.rules.low,
                                       isLowPowerMode: model.isLowPowerMode),
                        isSelected: model.selectedDeviceID == nil, selection: selection
                    ) { model.selectedDeviceID = nil }
                }
                ForEach(model.devices) { device in
                    DeviceRow(
                        name: device.name, symbol: device.kind.symbol, level: device.level,
                        flavor: Flavor(deviceLevel: device.level ?? 0, lowThreshold: model.settings.rules.deviceLow),
                        isSelected: model.selectedDeviceID == device.id, selection: selection
                    ) { model.selectedDeviceID = device.id }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: BrandTheme.Size.list(rows: model.devices.count + (model.snapshot == nil ? 0 : 1)))
    }
}
