#if DEBUG
import SwiftUI

/// Every component in every state that can stand still. Hover, press and focus answer to the pointer and the Tab key.
/// New components go in here first.
struct DesignSystemGallery: View {
    /// Stands in for a busy wallpaper, here and in the audit. Not a token, because no real screen may use it.
    static let wallpaper = Gradient(colors: [.yellow, .white, .blue, .black, .red, .white, .green])

    @Namespace private var glass
    @Namespace private var selection
    @State private var isExpanded = true

    var body: some View {
        GlassEffectContainer(spacing: BrandTheme.Space.xs) {
            VStack(spacing: BrandTheme.Space.s) {
                Group {
                    rings.glassCard("rings", in: glass, juice: Flavor.tangerine.rind)
                    type.glassCard("type", in: glass, juice: Flavor.lime.rind)
                    rows.glassCard("rows", in: glass)
                }
                .frame(width: BrandTheme.Size.panel.width)
                HStack {
                    Button("Default", systemImage: "gearshape.fill") {}
                    Button("Disabled", systemImage: "power") {}.disabled(true)
                }
                .buttonStyle(.glassCapsule)
                Button {} label: {
                    HStack(spacing: BrandTheme.Space.s) {
                        CitrusRing(level: 19, flavor: .grapefruit, diameter: BrandTheme.Size.popUpRing)
                        Text("19% Remaining").font(BrandTheme.Typeface.headline)
                        Spacer()
                    }
                }
                .buttonStyle(PopUpButtonStyle(isExpanded: true, juice: Flavor.grapefruit.rind))
            }
        }
        .padding(BrandTheme.Space.xl)
        .background(Self.wallpaper)
        .environment(\.appearsActive, true)
    }

    private var rings: some View {
        HStack(spacing: BrandTheme.Space.xs) {
            ForEach(Array(zip(Flavor.allCases, [64, 80, 35, 9])), id: \.0) { flavor, level in
                CitrusRing(level: level, flavor: flavor, isCharging: flavor == .lime, diameter: BrandTheme.Size.popUpRing)
            }
        }
        .padding(BrandTheme.Space.xs)
    }

    private var type: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                Text("64%").number(.hero)
                Text("100%").number(.level)
                Text("Headline").font(BrandTheme.Typeface.headline)
                Text("Detail at 6:02 AM.").font(BrandTheme.Typeface.detail)
                Text("Caption").font(BrandTheme.Typeface.caption).foregroundStyle(.textSecondary)
            }
            .padding(.horizontal, BrandTheme.Space.xs)
            DisclosureRow(title: "Details", isExpanded: $isExpanded)
            if isExpanded {
                Metric(title: "Cycle Count", text: "297", value: 297).padding(BrandTheme.Space.xs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rows: some View {
        VStack(spacing: BrandTheme.Space.xxs) {
            DeviceRow(name: "Selected", symbol: "macbook", level: 64, flavor: .tangerine, isSelected: true, selection: selection) {}
            DeviceRow(name: "Default", symbol: "headphones", level: 80, flavor: .tangerine, isSelected: false, selection: selection) {}
            DeviceRow(name: "Disabled", symbol: "keyboard.fill", level: 14, flavor: .grapefruit, isSelected: false, selection: selection) {}
                .disabled(true)
            DeviceRow(name: "No Level", symbol: "magicmouse.fill", level: nil, flavor: .tangerine, isSelected: false, selection: selection) {}
            Notice(text: "No connected devices.")
        }
    }
}

#Preview("Light") { DesignSystemGallery().preferredColorScheme(.light) }
#Preview("Dark") { DesignSystemGallery().preferredColorScheme(.dark) }
#Preview("Increase Contrast") {
    DesignSystemGallery().preferredColorScheme(.dark)
        .environment(\.forcedAccommodations, Accommodations(increasesContrast: true))
}
#Preview("Reduce Transparency") {
    DesignSystemGallery().preferredColorScheme(.light)
        .environment(\.forcedAccommodations, Accommodations(reducesTransparency: true))
}
#endif
