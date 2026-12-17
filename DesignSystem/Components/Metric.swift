import SwiftUI

/// A number with its unit, and its name below.
struct Metric: View {
    let title: LocalizedStringKey
    let number: String
    var unit = ""
    let value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: BrandTheme.Space.xxs / 2) {
                Text(number)
                    .number(.value)
                    .contentTransition(.numericText(value: value))
                    .animation(MotionTokens.morph, value: number)
                if !unit.isEmpty {
                    Text(unit).font(BrandTheme.Typeface.detail).foregroundStyle(.textSecondary)
                }
            }
            Text(title)
                .font(BrandTheme.Typeface.caption)
                .foregroundStyle(.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// What a section says when there is nothing to list.
struct Notice: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(BrandTheme.Typeface.detail)
            .foregroundStyle(.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: BrandTheme.Size.row)
    }
}
