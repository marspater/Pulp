import CoreBluetooth
import SwiftUI

enum PanelAction { case settings, quit }

struct PanelView: View {
    let model: AppModel
    let presence: Presence
    let margin: CGFloat
    let perform: (PanelAction) -> Void

    @Namespace private var glass

    var body: some View {
        // Separate pieces of glass that melt out of each other, the way Control Center does it.
        GlassEffectContainer(spacing: BrandTheme.Space.small) {
            VStack(spacing: BrandTheme.Space.medium) {
                if presence.isShown {
                    HeroCard(model: model)
                        .glassCard("hero", in: glass, tint: model.flavor.rind)
                        .transition(.juicy)
                    DevicesCard(model: model)
                        .glassCard("devices", in: glass)
                        .transition(.juicy)
                    footer
                        .transition(.juicy)
                }
            }
        }
        .frame(width: BrandTheme.panelWidth)
        .padding(margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await model.refreshWhileVisible() }
    }

    private var footer: some View {
        HStack {
            Button("Settings...", systemImage: "gearshape.fill") { perform(.settings) }
                .keyboardShortcut(",")
            Spacer()
            Button("Quit", systemImage: "power") { perform(.quit) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }
}

// MARK: - Hero

private struct HeroCard: View {
    let model: AppModel
    @State private var showsDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: BrandTheme.Space.medium) {
            HStack(spacing: BrandTheme.Space.large) {
                CitrusRing(level: level, flavor: model.flavor,
                           isCharging: model.selectedDevice == nil && model.snapshot?.state == .charging, diameter: 108)
                    .reacts(model.lastEvent.flatMap { Reaction($0.event) }, trigger: model.lastEvent?.count ?? 0)
                VStack(alignment: .leading, spacing: 2) {
                    Text(level.map { "\($0)%" } ?? "–")
                        .font(BrandTheme.Typeface.hero)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(level ?? 0)))
                    headline
                        .font(BrandTheme.Typeface.title)
                    subtitle
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.primary.opacity(0.75))
                        .contentTransition(.numericText())
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if model.selectedDevice == nil, let snapshot = model.snapshot {
                Button {
                    withAnimation(MotionTokens.morph) { showsDetails.toggle() }
                } label: {
                    HStack {
                        Text("Details")
                        Spacer()
                        Image(systemName: "chevron.down").rotationEffect(.degrees(showsDetails ? 180 : 0))
                    }
                    .font(BrandTheme.Typeface.caption)
                    .foregroundStyle(.primary.opacity(0.75))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.alignment, trigger: showsDetails)

                if showsDetails {
                    DetailsGrid(snapshot: snapshot, health: model.health)
                        .transition(.opacity)
                }
            }
        }
        .padding(BrandTheme.Space.large)
        .clipShape(.rect(cornerRadius: BrandTheme.Radius.card))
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
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                  alignment: .leading, spacing: BrandTheme.Space.medium) {
            if let health {
                cell("Maximum Capacity", "\(health.maximumCapacity)%", health.maximumCapacity)
            } else if let estimate = snapshot.metrics.estimatedHealth {
                cell("Maximum Capacity", "≈ \(estimate)%", estimate)
            }
            if let cycles = snapshot.metrics.cycleCount { cell("Cycle Count", "\(cycles)", cycles) }
            if let watts = snapshot.metrics.adapterWatts { cell("Charger", "\(watts) W", watts) }
            if let watts = snapshot.metrics.batteryWatts { cell("Battery", Self.watts(watts, signed: true), watts) }
            if let watts = snapshot.metrics.systemWatts { cell("This Mac", Self.watts(watts, signed: false), watts) }
            if let celsius = snapshot.metrics.temperature {
                cell("Temperature", Measurement(value: celsius, unit: UnitTemperature.celsius)
                    .formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0)))), celsius)
            }
        }
    }

    private static func watts(_ value: Double, signed: Bool) -> String {
        value.formatted(.number.precision(.fractionLength(1)).sign(strategy: signed ? .always(includingZero: false) : .automatic)) + " W"
    }

    private func cell(_ title: LocalizedStringKey, _ text: String, _ value: some BinaryInteger) -> some View {
        cell(title, text, Double(value))
    }

    private func cell(_ title: LocalizedStringKey, _ text: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(text)
                .font(BrandTheme.Typeface.value)
                .monospacedDigit()
                .contentTransition(.numericText(value: value))
                .animation(MotionTokens.morph, value: text)
            Text(title)
                .font(BrandTheme.Typeface.caption)
                .foregroundStyle(.primary.opacity(0.75))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Devices

private struct DevicesCard: View {
    let model: AppModel
    @Namespace private var selection

    var body: some View {
        VStack(spacing: 2) {
            if !model.settings.showsDevices {
                row(icon: "dot.radiowaves.left.and.right", isSelected: false) {
                    Text("Show Bluetooth Devices")
                    Spacer()
                } action: {
                    model.settings.showsDevices = true
                }
            } else if model.devices.isEmpty {
                Text(CBCentralManager.authorization == .denied
                    ? "Allow Bluetooth for Pulp in System Settings." : "No Connected Devices")
                    .font(BrandTheme.Typeface.caption)
                    .foregroundStyle(.primary.opacity(0.75))
                    .frame(maxWidth: .infinity, minHeight: 36)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        if let snapshot = model.snapshot {
                            row(icon: "macbook", isSelected: model.selectedDeviceID == nil) {
                                levelRow(String(localized: "This Mac"), snapshot.level, Flavor(
                                    snapshot: snapshot, lowThreshold: model.settings.rules.low,
                                    isLowPowerMode: model.isLowPowerMode))
                            } action: { model.selectedDeviceID = nil }
                        }
                        ForEach(model.devices) { device in
                            row(icon: device.kind.symbol, isSelected: model.selectedDeviceID == device.id) {
                                levelRow(device.name, device.level, Flavor(
                                    deviceLevel: device.level ?? 0, lowThreshold: model.settings.rules.deviceLow))
                            } action: { model.selectedDeviceID = device.id }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(CGFloat(model.devices.count + 1) * 42, 252))
            }
        }
        .padding(8)
        .animation(MotionTokens.morph, value: model.devices)
        .animation(MotionTokens.morph, value: model.selectedDeviceID)
        .animation(MotionTokens.morph, value: model.settings.showsDevices)
        .sensoryFeedback(.alignment, trigger: model.selectedDeviceID)
    }

    @ViewBuilder private func levelRow(_ name: String, _ level: Int?, _ flavor: Flavor) -> some View {
        Text(name).lineLimit(1)
        Spacer()
        if let level {
            Text("\(level)%")
                .monospacedDigit()
                .foregroundStyle(.primary.opacity(0.75))
                .contentTransition(.numericText(value: Double(level)))
            CitrusRing(level: level, flavor: flavor, diameter: 20)
        }
    }

    private func row(
        icon: String, isSelected: Bool, @ViewBuilder content: () -> some View, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: BrandTheme.Space.medium) {
                Image(systemName: icon).frame(width: 22)
                content()
            }
            .font(BrandTheme.Typeface.value)
            .padding(.horizontal, 10)
            .frame(height: 40)
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: BrandTheme.Radius.row + 4)
                    .fill(.primary.opacity(0.14))
                    .matchedGeometryEffect(id: "selection", in: selection)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct RowButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.primary.opacity(isHovered ? 0.06 : 0), in: .rect(cornerRadius: BrandTheme.Radius.row + 4))
            .scaleEffect(configuration.isPressed && !MotionTokens.isReduced ? 0.97 : 1)
            .onHover { isHovered = $0 }
            .animation(MotionTokens.touch, value: isHovered)
            .animation(MotionTokens.touch, value: configuration.isPressed)
    }
}
