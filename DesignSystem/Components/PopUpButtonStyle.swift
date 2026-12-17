import SwiftUI

/// The whole pop-up is one button: a drop that opens into a capsule. The fruit has to be its first view.
struct PopUpButtonStyle: ButtonStyle {
    /// Light from the fruit reaches the far end of the capsule.
    static let reach = Double(BrandTheme.Size.popUp.width / (BrandTheme.Size.popUpRing / 2))

    let isExpanded: Bool
    let sweep: Sweep

    func makeBody(configuration: Configuration) -> some View {
        let size = BrandTheme.Size.popUp
        configuration.label
            .padding(BrandTheme.Space.s)
            .padding(.trailing, isExpanded ? BrandTheme.Space.s : 0)
            .frame(width: isExpanded ? size.width : size.height, height: size.height)
            // The level must not stick out while the capsule opens.
            .clipShape(.capsule)
            .pointerFeedback(in: .capsule, isPressed: configuration.isPressed)
            .glassSurface(in: .capsule, juice: Ripple(position: sweep.position, sweep: sweep))
    }
}

private struct Ripple: View, Animatable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var position: Double
    let sweep: Sweep

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        Rectangle().fill(Citrus.ripple(
            sweep, at: position, radius: BrandTheme.Size.popUpRing / 2, spreads: sweep.spreads && !reduceMotion))
    }
}
