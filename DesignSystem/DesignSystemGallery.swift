#if DEBUG
import SwiftUI

/// Every component in every state that can stand still. Hover, press and focus answer to the pointer and the Tab key.
/// New components go in here first.
struct DesignSystemGallery: View {
    /// Stands in for a busy wallpaper, here and in the audit. Not a token, because no real screen may use it.
    static let wallpaper = Gradient(colors: [.yellow, .white, .blue, .black, .red, .white, .green])

    @Namespace private var selection
    @State private var isExpanded = true

    var body: some View {
        VStack(spacing: BrandTheme.Space.s) {
            VStack(spacing: 0) {
                rings
                type
                SectionDivider()
                rows
                SectionDivider()
                HStack {
                    Button("Default") {}
                    Spacer()
                    Button("Disabled") {}.disabled(true)
                }
                .font(BrandTheme.Typeface.label)
                .buttonStyle(.footer)
            }
            .glassShell(juice: Flavor.tangerine.rind, beak: BrandTheme.Size.panel.width / 2)
            .frame(width: BrandTheme.Size.panel.width)
            ForEach([0.15, 0.35, 1], id: \.self) { PopUpStage(progress: $0) }
        }
        .padding(BrandTheme.Space.xl)
        .background(Self.wallpaper)
        .environment(\.appearsActive, true)
    }

    private var rings: some View {
        HStack(spacing: BrandTheme.Space.xs) {
            ForEach(Array(zip(Flavor.allCases, [64, 80, 35, 9])), id: \.0) { flavor, level in
                CitrusRing(level: level, flavor: flavor, diameter: BrandTheme.Size.popUpRing)
            }
        }
        .padding(BrandTheme.Space.xs)
    }

    private var type: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                Text(64.percent, number: .hero)
                Text(100.percent, number: .level)
                Text("Headline").font(BrandTheme.Typeface.headline)
                Text("Detail at 6:02 AM.").font(BrandTheme.Typeface.detail)
                Text("Caption").font(BrandTheme.Typeface.caption).foregroundStyle(.textSecondary)
            }
            .padding(.horizontal, BrandTheme.Space.xs)
            DisclosureRow(title: "Details", isExpanded: $isExpanded)
            if isExpanded {
                HStack {
                    Metric(title: "Cycle Count", number: "297", value: 297)
                    Metric(title: "Battery", number: "+42", unit: "W", value: 42)
                }
                .padding(BrandTheme.Space.xs)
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

/// The pop-up while power arrives, frozen. The audit measures its text at the brightest moment.
struct PopUpStage: View {
    let progress: Double

    var body: some View {
        Button {} label: {
            HStack(spacing: BrandTheme.Space.s) {
                CitrusRing(level: 64, sweep: sweep, diameter: BrandTheme.Size.popUpRing)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Charging…").font(BrandTheme.Typeface.headline)
                    Text("Calculating…").font(BrandTheme.Typeface.caption).foregroundStyle(.textSecondary)
                }
                Spacer()
                Text(64.percent, number: .level)
            }
        }
        .buttonStyle(PopUpButtonStyle(isExpanded: true, sweep: sweep))
    }

    private var sweep: Sweep {
        var sweep = Sweep(.tangerine, reach: PopUpButtonStyle.reach)
        sweep.start(towards: .lime)
        sweep.finish(at: progress)
        return sweep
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
