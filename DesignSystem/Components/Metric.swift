import SwiftUI

/// A number with its name below.
struct Metric: View {
    let title: LocalizedStringKey
    let text: String
    let value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(text)
                .number(.value)
                .contentTransition(.numericText(value: value))
                .animation(MotionTokens.morph, value: text)
            Text(title)
                .font(BrandTheme.Typeface.caption)
                .foregroundStyle(.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What a card says when there is nothing to list.
struct Notice: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(BrandTheme.Typeface.caption)
            .foregroundStyle(.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: BrandTheme.Size.row)
    }
}
