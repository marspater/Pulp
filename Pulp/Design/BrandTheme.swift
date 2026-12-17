import SwiftUI

/// Every colour, size and material in the app.
enum BrandTheme {
    enum Space {
        static let small: CGFloat = 6
        static let medium: CGFloat = 12
        static let large: CGFloat = 18
    }

    enum Radius {
        static let card: CGFloat = 26
        static let row: CGFloat = 14
    }

    enum Typeface {
        static let hero = Font.system(size: 44, weight: .bold, design: .rounded)
        static let title = Font.system(.headline, design: .rounded)
        static let value = Font.system(.body, design: .rounded, weight: .semibold)
        static let caption = Font.system(.caption, design: .rounded, weight: .medium)
    }

    static let panelWidth: CGFloat = 320
}

/// The fruit the battery is currently made of.
enum Flavor {
    case tangerine, lime, lemon, strawberry

    init(snapshot: BatterySnapshot, lowThreshold: Int, isLowPowerMode: Bool) {
        self = if snapshot.state.isPluggedIn { .lime }
        else if snapshot.level <= max(lowThreshold, 10) { .strawberry }
        else if isLowPowerMode { .lemon }
        else { .tangerine }
    }

    init(deviceLevel: Int, lowThreshold: Int) {
        self = deviceLevel <= max(lowThreshold, 10) ? .strawberry : .tangerine
    }

    var flesh: Color {
        switch self {
        case .tangerine: Color(hex: 0xFFA62B)
        case .lime: Color(hex: 0xA6E22E)
        case .lemon: Color(hex: 0xFFE04A)
        case .strawberry: Color(hex: 0xFF6B81)
        }
    }

    var rind: Color {
        switch self {
        case .tangerine: Color(hex: 0xFF7A00)
        case .lime: Color(hex: 0x3FB618)
        case .lemon: Color(hex: 0xFFB800)
        case .strawberry: Color(hex: 0xF0234B)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.displayP3, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension View {
    /// A Liquid Glass card. Keep cards side by side in one `GlassEffectContainer`, never glass on glass.
    func glassCard(_ id: String, in namespace: Namespace.ID, tint: Color? = nil) -> some View {
        juiced(with: tint, in: .rect(cornerRadius: BrandTheme.Radius.card))
            .glassEffect(.regular, in: .rect(cornerRadius: BrandTheme.Radius.card))
            .glassEffectID(id, in: namespace)
            .glassEffectTransition(.materialize)
    }

    /// Colour on the glass instead of `Glass.tint`, which disappears whenever the window isn't key.
    func juiced(with tint: Color?, in shape: some Shape) -> some View {
        background((tint ?? .clear).opacity(tint == nil ? 0 : 0.22).gradient, in: shape)
    }
}
