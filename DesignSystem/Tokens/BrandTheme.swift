import SwiftUI

/// Sizes and type. Colours are in `ColorToken` and `Flavor`, animations in `MotionTokens`.
nonisolated enum BrandTheme {
    /// Steps of 4. Everything that touches something else uses one of these.
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }

    enum Radius {
        static let shell: CGFloat = 28
        /// Shares its centre with the corner of the shell, because rows sit `Space.xs` inside it.
        static let row = shell - Space.xs
        /// The battery in the menu bar.
        static let glyph: CGFloat = 4.2
    }

    enum Size {
        static let panel = CGSize(width: 320, height: 700)
        static let popUp = CGSize(width: 352, height: 88)
        static let settings = CGSize(width: 460, height: 560)
        static let row: CGFloat = 40
        static let compactRow: CGFloat = 32
        static let icon: CGFloat = 24
        /// The bump on top of the panel that points at the menu bar icon. It fills the gap under the menu bar.
        static let beak = CGSize(width: 40, height: Space.xs)
        /// An app icon tile in Settings, big enough to tell the three apart.
        static let appIcon: CGFloat = 80
        /// Around the chosen tile.
        static let selectionRing: CGFloat = 2
        /// Where the tint of the panel has faded out.
        static let juice: CGFloat = 220
        static let heroRing: CGFloat = 120
        static let popUpRing: CGFloat = 64
        static let rowRing: CGFloat = 20

        /// The battery in the menu bar. Whole points, so every edge lands on a pixel at 1x as well as at 2x.
        enum Glyph {
            /// At its narrowest. As even as the 22 pt menu bar, so it can sit in the middle on whole pixels.
            static let body = CGSize(width: 25, height: 12)
            static let nub = CGSize(width: 2, height: 4)
            /// Left of the body, and between body and nub.
            static let gap: CGFloat = 1
            /// Above and below the body.
            static let margin: CGFloat = 2
        }

        /// Height of a list that starts to scroll after `limit` rows. Half of the next row shows that there is more.
        static func list(rows: Int, limit: Int = 6) -> CGFloat {
            let full = CGFloat(min(rows, limit))
            return max(full * (row + Space.xxs) - Space.xxs, 0) + (rows > limit ? Space.xxs + row / 2 : 0)
        }
    }

    /// Words are set in SF Pro, numbers of their own in `Number`.
    enum Typeface {
        static let headline = Font.system(.title3, weight: .semibold)
        static let label = Font.system(.body, weight: .medium)
        static let detail = Font.system(.callout, weight: .medium).monospacedDigit()
        static let caption = Font.system(.subheadline, weight: .medium).monospacedDigit()
        static let symbol = Font.system(size: 34)
        /// "Pulp" in About. The only place for SF Rounded.
        static let wordmark = Font.system(size: 34, weight: .bold, design: .rounded)
    }

    static let disabledOpacity = 0.4
}
