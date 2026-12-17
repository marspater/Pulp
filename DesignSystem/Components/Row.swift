import SwiftUI

/// Anything clickable inside a card: a full-width row that lights up under the pointer.
struct RowButtonStyle: ButtonStyle {
    var height = BrandTheme.Size.row

    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration, height: height)
    }

    private struct Row: View {
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false
        let configuration: Configuration
        let height: CGFloat

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: BrandTheme.Radius.row)
            configuration.label
                .padding(.horizontal, BrandTheme.Space.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: height)
                .background {
                    if isEnabled, isHovered { shape.fill(.rowHover) }
                }
                .contentShape([.interaction, .focusEffect], shape)
                .scaleEffect(configuration.isPressed && !MotionTokens.isReduced ? 0.97 : 1)
                .opacity(isEnabled ? 1 : BrandTheme.disabledOpacity)
                .onHover { isHovered = $0 }
                .animation(MotionTokens.touch, value: isHovered)
                .animation(MotionTokens.touch, value: configuration.isPressed)
        }
    }
}

extension ButtonStyle where Self == RowButtonStyle {
    static var row: RowButtonStyle { .init() }
    static var compactRow: RowButtonStyle { .init(height: BrandTheme.Size.compactRow) }
}

/// Symbol, text and whatever belongs on the right.
struct RowLabel<Trailing: View>: View {
    let title: Text
    let symbol: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: BrandTheme.Space.s) {
            Image(systemName: symbol)
                .frame(width: BrandTheme.Size.icon)
                .accessibilityHidden(true)
            title.lineLimit(1)
            Spacer(minLength: 0)
            trailing
        }
        .font(BrandTheme.Typeface.value)
    }
}

/// A device with its level. The selection slides between rows that share a namespace.
struct DeviceRow: View {
    let name: String
    let symbol: String
    let level: Int?
    let flavor: Flavor
    let isSelected: Bool
    let selection: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RowLabel(title: Text(name), symbol: symbol) {
                if let level {
                    Text("\(level)%")
                        .monospacedDigit()
                        .foregroundStyle(.textSecondary)
                        .contentTransition(.numericText(value: Double(level)))
                    CitrusRing(level: level, flavor: flavor, diameter: BrandTheme.Size.rowRing)
                }
            }
        }
        .buttonStyle(.row)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: BrandTheme.Radius.row)
                    .fill(.rowSelection)
                    .matchedGeometryEffect(id: "selection", in: selection)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Opens and closes more of the card it is in.
struct DisclosureRow: View {
    let title: LocalizedStringKey
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            withAnimation(MotionTokens.morph) { isExpanded.toggle() }
        } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .font(BrandTheme.Typeface.caption)
            .foregroundStyle(.textSecondary)
        }
        .buttonStyle(.compactRow)
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
        .sensoryFeedback(.alignment, trigger: isExpanded)
    }
}
