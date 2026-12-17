import SwiftUI

/// Hover, press and disabled for every custom button, and the shape of its click area and focus ring.
/// Interactive glass has feedback of its own, but it hardly shows through `backing`.
private struct PointerFeedback<S: Shape>: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false
    let shape: S
    let isPressed: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isEnabled ? 1 : BrandTheme.disabledOpacity)
            .background {
                if isEnabled, isHovered { shape.fill(.hoverFill) }
            }
            .contentShape([.interaction, .focusEffect], shape)
            .scaleEffect(isPressed && !MotionTokens.isReduced ? 0.97 : 1)
            .onHover { isHovered = $0 }
            .animation(MotionTokens.touch, value: isHovered)
            .animation(MotionTokens.touch, value: isPressed)
    }
}

extension View {
    func pointerFeedback(in shape: some Shape, isPressed: Bool) -> some View {
        modifier(PointerFeedback(shape: shape, isPressed: isPressed))
    }
}
