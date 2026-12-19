import SwiftUI

/// Anything clickable inside the shell: a row that lights up under the pointer.
struct RowButtonStyle: ButtonStyle {
    var height = BrandTheme.Size.row
    var fillsWidth = true
    /// Pressing the chosen one does nothing, so it doesn't pretend to give way.
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, BrandTheme.Space.xs)
            .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: .leading)
            .frame(height: height)
            .pointerFeedback(in: .rect(cornerRadius: BrandTheme.Radius.row), isPressed: configuration.isPressed && !isSelected)
    }
}

extension ButtonStyle where Self == RowButtonStyle {
    static var row: RowButtonStyle { .init() }
    static var compactRow: RowButtonStyle { .init(height: BrandTheme.Size.compactRow) }
    /// As wide as its label, for actions side by side.
    static var footer: RowButtonStyle { .init(height: BrandTheme.Size.compactRow, fillsWidth: false) }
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
            title.lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            trailing
        }
        .font(BrandTheme.Typeface.label)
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
                    Text(level.percent, number: .row)
                        // Secondary text gets too faint on the selection.
                        .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.textSecondary))
                        .contentTransition(.numericText(value: Double(level)))
                    CitrusRing(level: level, flavor: flavor, diameter: BrandTheme.Size.rowRing)
                }
            }
        }
        .buttonStyle(RowButtonStyle(isSelected: isSelected))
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

/// Opens and closes more of the section it is in.
struct DisclosureRow: View {
    let title: String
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
