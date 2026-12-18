import SwiftUI

/// What someone asked macOS for in System Settings > Accessibility > Display.
nonisolated struct Accommodations: Hashable {
    var increasesContrast = false
    var reducesTransparency = false
}

nonisolated extension EnvironmentValues {
    /// Lets the gallery and the audit show a look without changing the Mac's settings. Nil follows the settings.
    @Entry var forcedAccommodations: Accommodations?

    var accommodations: Accommodations {
        forcedAccommodations ?? Accommodations(
            increasesContrast: colorSchemeContrast == .increased, reducesTransparency: accessibilityReduceTransparency)
    }
}

/// Every colour that isn't fruit. Primary text is the system's `.primary`.
nonisolated struct ColorToken: ShapeStyle {
    fileprivate enum Role { case textSecondary, textError, backing, hoverFill, rowSelection }
    fileprivate let role: Role

    func resolve(in environment: EnvironmentValues) -> Color {
        let isDark = environment.colorScheme == .dark
        let accommodations = environment.accommodations
        let contrast = accommodations.increasesContrast
        return switch role {
        case .textSecondary: Color.primary.opacity(contrast ? 1 : 0.9)
        case .textError: Color(hex: isDark ? 0xFF8A9B : 0xC4123A)
        case .backing: (isDark ? Color.black : .white)
            .opacity(accommodations.reducesTransparency ? 1 : contrast ? 0.85 : isDark ? 0.7 : 0.35)
        case .hoverFill: Color.primary.opacity(contrast ? 0.16 : 0.07)
        case .rowSelection: Color.primary.opacity(contrast ? 0.24 : 0.12)
        }
    }
}

nonisolated extension ShapeStyle where Self == ColorToken {
    /// Captions and supporting values.
    static var textSecondary: ColorToken { .init(role: .textSecondary) }
    static var textError: ColorToken { .init(role: .textError) }
    /// Between glass and content. Apps can't read the Liquid Glass slider, so this keeps text readable at its
    /// clearest setting. `ContrastTests` holds the result to 4.5:1.
    static var backing: ColorToken { .init(role: .backing) }
    static var hoverFill: ColorToken { .init(role: .hoverFill) }
    static var rowSelection: ColorToken { .init(role: .rowSelection) }
}

/// The fruit the battery is currently made of. The only brand colours, and each one means something.
nonisolated enum Flavor: CaseIterable {
    /// On battery, plugged in or full, Low Power Mode, low or too hot. In the menu bar, lemon means nearly low.
    /// The last one was called strawberry until somebody looked at it.
    case tangerine, lime, lemon, grapefruit

    /// How much of the rind tints the glass.
    static let juice = 0.22
    /// How much flesh is in the light that runs through the pop-up, at most, where there is text.
    static let crest = 0.28

    init(snapshot: BatterySnapshot, lowThreshold: Int, isLowPowerMode: Bool) {
        let onBattery = Self(deviceLevel: snapshot.level, lowThreshold: lowThreshold)
        self = if snapshot.state.isPluggedIn { .lime }
        else if isLowPowerMode, onBattery != .grapefruit { .lemon }
        else { onBattery }
    }

    /// The one place that decides what low means. Turning the warning off doesn't make 10% any fuller.
    init(deviceLevel: Int, lowThreshold: Int) {
        self = deviceLevel <= max(lowThreshold, 10) ? .grapefruit : .tangerine
    }

    var flesh: Color {
        switch self {
        case .tangerine: Color(hex: 0xFFA62B)
        case .lime: Color(hex: 0xA6E22E)
        case .lemon: Color(hex: 0xFFE04A)
        case .grapefruit: Color(hex: 0xFF6B81)
        }
    }

    var rind: Color {
        switch self {
        case .tangerine: Color(hex: 0xFF7A00)
        case .lime: Color(hex: 0x3FB618)
        case .lemon: Color(hex: 0xFFB800)
        case .grapefruit: Color(hex: 0xF0234B)
        }
    }
}

private nonisolated extension Color {
    init(hex: UInt32) {
        self.init(.displayP3, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
