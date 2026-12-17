import SwiftUI
import Testing

/// Text on glass stays readable over any wallpaper, at the clearest setting of the Liquid Glass slider.
struct ContrastTests {
    nonisolated struct Look: CustomTestStringConvertible {
        var scheme: ColorScheme
        var accommodations: Accommodations
        var testDescription: String { "\(scheme) \(accommodations)" }

        /// What bare Liquid Glass looks like over its worst background, measured on macOS 27.3 with the slider at
        /// "clear": dark glass over a white window, light glass over a black one.
        var glass: Double { scheme == .dark ? 0.63 : 0.48 }

        var environment: EnvironmentValues {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            environment.forcedAccommodations = accommodations
            return environment
        }
    }

    nonisolated static let looks = [ColorScheme.light, .dark].flatMap { scheme in
        [Accommodations(), Accommodations(increasesContrast: true), Accommodations(reducesTransparency: true)]
            .map { Look(scheme: scheme, accommodations: $0) }
    }

    @Test(arguments: looks, [nil] + Flavor.allCases)
    func textOnGlass(look: Look, flavor: Flavor?) {
        var surface = SIMD3(repeating: look.glass)
        surface = paint(ColorToken.backing, over: surface, in: look)
        if let flavor { surface = paint(flavor.rind.opacity(Flavor.juice), over: surface, in: look) }
        #expect(contrast(of: Color.primary, on: surface, in: look) >= 4.5)
        #expect(contrast(of: ColorToken.textSecondary, on: surface, in: look) >= 4.5)
    }

    /// The light that runs through the pop-up is brighter than its tint.
    @Test(arguments: looks)
    func textOnRipple(look: Look) {
        var surface = paint(ColorToken.backing, over: SIMD3(repeating: look.glass), in: look)
        surface = paint(Flavor.lime.flesh.opacity(Flavor.crest), over: surface, in: look)
        #expect(contrast(of: Color.primary, on: surface, in: look) >= 4.5)
        #expect(contrast(of: ColorToken.textSecondary, on: surface, in: look) >= 4.5)
    }

    /// The worst a row can get: selected and under the pointer.
    @Test(arguments: looks)
    func textOnRows(look: Look) {
        var surface = paint(ColorToken.backing, over: SIMD3(repeating: look.glass), in: look)
        surface = paint(ColorToken.rowSelection, over: surface, in: look)
        surface = paint(ColorToken.hoverFill, over: surface, in: look)
        #expect(contrast(of: Color.primary, on: surface, in: look) >= 4.5)
        #expect(contrast(of: ColorToken.textSecondary, on: surface, in: look) >= 4.5)
    }

    @Test(arguments: looks)
    func errorsInSettings(look: Look) {
        let window = SIMD3(repeating: look.scheme == .dark ? 0.15 : 0.96)
        #expect(contrast(of: ColorToken.textError, on: window, in: look) >= 4.5)
    }

    private func paint(_ token: ColorToken, over surface: SIMD3<Double>, in look: Look) -> SIMD3<Double> {
        paint(token.resolve(in: look.environment), over: surface, in: look)
    }

    private func paint(_ color: Color, over surface: SIMD3<Double>, in look: Look) -> SIMD3<Double> {
        let color = color.resolve(in: look.environment)
        let top = SIMD3(Double(color.red), Double(color.green), Double(color.blue))
        return surface + (top - surface) * Double(color.opacity)
    }

    private func contrast(of text: ColorToken, on surface: SIMD3<Double>, in look: Look) -> Double {
        contrast(of: text.resolve(in: look.environment), on: surface, in: look)
    }

    private func contrast(of text: Color, on surface: SIMD3<Double>, in look: Look) -> Double {
        let a = luminance(paint(text, over: surface, in: look)), b = luminance(surface)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func luminance(_ color: SIMD3<Double>) -> Double {
        func linear(_ value: Double) -> Double {
            let value = min(max(value, 0), 1)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.x) + 0.7152 * linear(color.y) + 0.0722 * linear(color.z)
    }
}
