import CoreBluetooth
import SwiftUI

enum PanelAction { case settings, quit }

struct PanelView: View {
    let model: AppModel
    let presence: Presence
    let perform: (PanelAction) -> Void

    var body: some View {
        ZStack {
            if presence.isShown {
                VStack(spacing: 0) {
                    Hero(model: model, presence: presence)
                    SectionDivider()
                    Devices(model: model)
                    SectionDivider()
                    footer
                }
                .glassShell(juice: model.flavor.rind)
                .animation(MotionTokens.morph, value: model.flavor)
                .transition(.juicy)
            }
        }
        .frame(width: BrandTheme.Size.panel.width)
        .padding(BrandTheme.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await model.refreshWhileVisible() }
    }

    private var footer: some View {
        HStack {
            Button("Settings…") { perform(.settings) }
                .keyboardShortcut(",")
            Spacer()
            Button("Quit") { perform(.quit) }
                .keyboardShortcut("q")
        }
        .font(BrandTheme.Typeface.label)
        .buttonStyle(.footer)
    }
}

// MARK: - Hero

private struct Hero: View {
    let model: AppModel
    @Bindable var presence: Presence

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: BrandTheme.Space.m) {
                SweepReader(Sweep(model.flavor)) {
                    CitrusRing(level: level, sweep: $0, diameter: BrandTheme.Size.heroRing)
                }
                // Another device is another fruit. It fades in, because no power arrived.
                .id(model.selectedDeviceID)
                .transition(.opacity)
                .reacts(model.lastEvent.flatMap { Reaction($0.event) }, trigger: model.lastEvent?.count ?? 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(level.map { "\($0)%" } ?? "–")
                        .number(.hero)
                        .contentTransition(.numericText(value: Double(level ?? 0)))
                    headline
                        .font(BrandTheme.Typeface.headline)
                    subtitle
                        .font(BrandTheme.Typeface.detail)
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
                    Details(readings: snapshot.readings(health: model.health))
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

private struct Details: View {
    let readings: [Reading]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: BrandTheme.Space.m), count: 2),
                  alignment: .leading, spacing: BrandTheme.Space.s) {
            ForEach(readings, id: \.kind) { reading in
                let (number, unit) = reading.text
                Metric(title: reading.kind.title, number: number, unit: unit, value: reading.value)
            }
        }
    }
}

private extension Reading.Kind {
    var title: LocalizedStringKey {
        switch self {
        case .maximumCapacity: "Maximum Capacity"
        case .cycleCount: "Cycle Count"
        case .system: "This Mac"
        case .temperature: "Temperature"
        case .charger: "Charger"
        case .battery: "Battery"
        }
    }
}

private extension Reading {
    /// Whole numbers only. Neon gives a decimal point the width of a digit, which tears a number apart.
    var text: (number: String, unit: String) {
        // Adding zero turns "-0" into "0". Maths teachers may look away now.
        let whole = value.rounded() + 0
        switch kind {
        case .maximumCapacity: return ((isEstimate ? "≈" : "") + whole.formatted() + "%", "")
        case .cycleCount: return (whole.formatted(), "")
        case .system, .charger: return (whole.formatted(), "W")
        case .battery: return (whole.formatted(.number.sign(strategy: .always(includingZero: false))), "W")
        case .temperature:
            let text = Measurement(value: value, unit: UnitTemperature.celsius).formatted(
                .measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0))).attributed)
            func part(_ kind: AttributeScopes.FoundationAttributes.MeasurementAttribute.Component) -> String {
                text.runs.filter { $0.measurement == kind }.map { String(text[$0.range].characters) }.joined()
            }
            return (part(.value), part(.unit))
        }
    }
}

// MARK: - Devices

private struct Devices: View {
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
        // Permanent scroll bars would cover the fruit. Half a row at the end says the same.
        .scrollIndicators(.never)
        .frame(height: BrandTheme.Size.list(rows: model.devices.count + (model.snapshot == nil ? 0 : 1)))
    }
}
