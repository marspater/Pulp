import CoreText
import SwiftUI

/// Numbers are set in Monaspace Neon, where every digit is equally wide, and words in `BrandTheme.Typeface`.
/// Neon has no optical sizes, so each size brings its own tracking. It gets too dense below 13 points.
struct Number {
    static let hero = Number(size: 52, weight: 600, tracking: -0.04)
    static let level = Number(size: 22, weight: 600, tracking: -0.03)
    static let value = Number(size: 16, weight: 600, tracking: -0.02)
    static let row = Number(size: 13, weight: 500, tracking: 0)

    let font: Font
    let tracking: CGFloat

    private init(size: CGFloat, weight: Int, tracking: CGFloat) {
        font = Neon.font(size: size, weight: weight).map(Font.init) ?? .system(size: size, weight: .semibold).monospacedDigit()
        self.tracking = tracking * size
    }
}

extension Text {
    func number(_ number: Number) -> Text { font(number.font).tracking(number.tracking) }
}

/// The variable font in the bundle. It isn't installed or registered, so only Pulp sees it.
enum Neon {
    private final class BundleToken {}
    private static let weightAxis = 0x77676874 // "wght"

    private static let descriptor: CTFontDescriptor? = Bundle(for: BundleToken.self)
        .url(forResource: "MonaspaceNeon", withExtension: "ttf")
        .flatMap { CTFontManagerCreateFontDescriptorsFromURL($0 as CFURL) as? [CTFontDescriptor] }?.first

    static func font(size: CGFloat, weight: Int) -> CTFont? {
        guard let descriptor else { return nil }
        let attributes: [CFString: Any] = [
            kCTFontVariationAttribute: [weightAxis: weight],
            // A plain zero. The usual one has a dot, which makes "100%" look like a terminal,
            // and that is no word to use near a battery.
            kCTFontFeatureSettingsAttribute: [[kCTFontOpenTypeFeatureTag: "cv01", kCTFontOpenTypeFeatureValue: 1]],
        ]
        return CTFontCreateWithFontDescriptor(
            CTFontDescriptorCreateCopyWithAttributes(descriptor, attributes as CFDictionary), size, nil)
    }
}
