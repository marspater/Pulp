import CoreBluetooth
import SwiftUI

enum PanelAction { case settings, quit }

struct PanelView: View {
    let model: AppModel
    let presence: Presence
    /// The x of the menu bar icon over the glass. Nil without an icon to point at.
    var beak: CGFloat?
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
                .glassShell(juice: model.flavor.rind, beak: beak)
                .animation(MotionTokens.morph, value: model.flavor)
                // The same again out here, or the footer and the glass jump ahead while the rows are still on their way.
                .animation(MotionTokens.morph, value: model.selectedDeviceID)
                .animation(MotionTokens.morph, value: model.devices)
                .animation(MotionTokens.morph, value: model.settings.showsDevices)
                .transition(.juicy(from: UnitPoint(x: (beak ?? BrandTheme.Size.panel.width / 2) / BrandTheme.Size.panel.width, y: 0)))
            }
        }
        .frame(width: BrandTheme.Size.panel.width)
        .padding(BrandTheme.Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task { await model.refreshWhileVisible() }
    }

    private var footer: some View {
        HStack {
            Button(model.settings.voice.settings) { perform(.settings) }
                .keyboardShortcut(",")
                .plainly(Voice.serious.settings)
            Spacer()
            Button(model.settings.voice.quit) { perform(.quit) }
                .keyboardShortcut("q")
                .plainly(Voice.serious.quit)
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
                // In a stack of its own, so the old fruit and the new one share a place while they trade.
                ZStack {
                    SweepReader(Sweep(model.flavor)) {
                        CitrusRing(level: level, sweep: $0, diameter: BrandTheme.Size.heroRing)
                    }
                    // Another device is another fruit. It fades in, because no power arrived.
                    .id(model.selectedDeviceID)
                    .transition(.opacity)
                }
                .frame(width: BrandTheme.Size.heroRing, height: BrandTheme.Size.heroRing)
                .reacts(reaction, trigger: model.lastEvent?.count ?? 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(level?.percent ?? "–", number: .hero)
                        .contentTransition(.numericText(value: Double(level ?? 0)))
                        // The big figures carry air above them, which would sit the column low against the ring.
                        .padding(.top, -BrandTheme.Space.xs)
                    // Another device is other words. Stacked, so the old ones leave from where the new ones arrive.
                    ZStack(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 0) {
                            headline
                                .font(BrandTheme.Typeface.headline)
                                .contentTransition(.numericText())
                            subtitle
                                .font(BrandTheme.Typeface.detail)
                                .foregroundStyle(.textSecondary)
                                .contentTransition(.numericText())
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .id(model.selectedDeviceID)
                        .transition(.fadeThrough)
                    }
                }
                // Not a Spacer. Even an empty one charges for the gap next to it.
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(BrandTheme.Space.xs)
            .accessibilityElement(children: .combine)

            if model.selectedDevice == nil, let snapshot = model.snapshot {
                DisclosureRow(title: voice.details, isExpanded: $presence.showsDetails)
                    .plainly(Voice.serious.details)
                    // Gone before the device rows move up into its place.
                    .transition(.fadeThrough)
                if presence.showsDetails {
                    Details(readings: snapshot.readings(health: model.health), voice: voice)
                        .padding(BrandTheme.Space.xs)
                        // Faded as one picture. The rolling figures otherwise stay solid while their names go.
                        .compositingGroup()
                        .transition(.fadeThrough)
                }
            }
        }
        .animation(MotionTokens.pour, value: level)
        .animation(MotionTokens.morph, value: model.snapshot?.state)
        .animation(MotionTokens.morph, value: model.selectedDeviceID)
    }

    private var voice: Voice { model.settings.voice }
    /// By the level alone. A hot Mac is grapefruit too, but not running on pulp.
    private var isLow: Bool { (model.selectedDevice == nil ? model.batteryFlavor : model.flavor) == .grapefruit }

    /// Only the fruit it happened to moves. The Mac doesn't shiver because the mouse is hungry.
    private var reaction: Reaction? {
        guard let event = model.lastEvent?.event else { return nil }
        let isOnScreen = if case .deviceLow(let id, _, _, _) = event { model.selectedDevice?.id == id } else { model.selectedDevice == nil }
        return isOnScreen ? Reaction(event) : nil
    }

    private var level: Int? {
        if let device = model.selectedDevice { device.level } else { model.snapshot?.level }
    }

    @ViewBuilder private var headline: some View {
        if let device = model.selectedDevice {
            Text(device.name)
                .lineLimit(2)
                .truncationMode(.middle)
                .fixedSize(horizontal: false, vertical: true)
                .help(device.name)
        } else if let snapshot = model.snapshot {
            Text(voice.headline(snapshot, isLow: isLow, isLowPowerMode: model.isLowPowerMode))
                .plainly(Voice.serious.headline(snapshot, isLow: isLow, isLowPowerMode: model.isLowPowerMode))
        } else {
            Text("No Battery")
        }
    }

    @ViewBuilder private var subtitle: some View {
        if let device = model.selectedDevice {
            let text = voice.summary(device, isLow: isLow)
            if !text.isEmpty { Text(text).plainly(Voice.serious.summary(device, isLow: isLow)) }
        } else if let snapshot = model.snapshot {
            Text(voice.summary(snapshot, isLow: isLow))
                .plainly(String(Voice.serious.summary(snapshot).characters))
            if model.isLowPowerMode { Label("Low Power Mode", systemImage: "leaf.fill") }
            // With the panel open there is no pop-up, and a shivering fruit could just as well be cold.
            if model.isHot { Label("Overheating", systemImage: "thermometer.sun.fill") }
        }
    }
}

private struct Details: View {
    let readings: [Reading]
    let voice: Voice

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: BrandTheme.Space.m), count: 2),
                  alignment: .leading, spacing: BrandTheme.Space.s) {
            ForEach(readings, id: \.kind) { reading in
                let (number, unit) = reading.text
                Metric(title: voice.label(reading.kind), number: number, unit: unit, value: reading.value)
                    .plainly([number, unit, Voice.serious.label(reading.kind)].filter { !$0.isEmpty }.joined(separator: " "))
            }
        }
    }
}

private extension Reading {
    /// Whole numbers only. Neon gives a decimal point the width of a digit, which tears a number apart.
    private var watt: String { String(localized: "W", comment: "The unit watt.") }

    var text: (number: String, unit: String) {
        // Adding zero turns "-0" into "0". Maths teachers may look away now.
        let whole = value.rounded() + 0
        switch kind {
        case .maximumCapacity: return ((isEstimate ? "≈" : "") + Int(whole).percent, "")
        case .cycleCount: return (whole.formatted(), "")
        case .system, .charger: return (whole.formatted(), watt)
        case .battery: return (whole.formatted(.number.sign(strategy: .always(includingZero: false))), watt)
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
                if CBCentralManager.authorization == .denied {
                    Notice(text: String(localized: "Allow Bluetooth for Pulp in System Settings."))
                } else if CBCentralManager.authorization == .restricted {
                    // Managed Macs and Screen Time. The switch is out of reach, so don't point at it.
                    Notice(text: String(localized: "Bluetooth is restricted on this Mac. Ask whoever manages it."))
                } else {
                    Notice(text: model.settings.voice.noDevices).plainly(Voice.serious.noDevices)
                }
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
                    let flavor = Flavor(deviceLevel: device.level ?? 0, lowThreshold: model.settings.rules.deviceLow)
                    DeviceRow(
                        name: device.name, symbol: device.kind.symbol, level: device.level, flavor: flavor,
                        isSelected: model.selectedDeviceID == device.id, selection: selection
                    ) { model.selectedDeviceID = device.id }
                    .help(Voice.serious.summary(device, isLow: flavor == .grapefruit))
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        // Permanent scroll bars would cover the fruit. Half a row at the end says the same.
        .scrollIndicators(.never)
        .frame(height: BrandTheme.Size.list(rows: model.devices.count + (model.snapshot == nil ? 0 : 1)))
    }
}
