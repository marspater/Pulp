import SwiftUI

/// The only place that puts Liquid Glass on screen: glass, then `backing`, then juice, then content.
/// Side by side in one `GlassEffectContainer`, never glass on glass.
private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    let juice: Color?

    func body(content: Content) -> some View {
        content
            // Not `Glass.tint`, which disappears whenever the window isn't key.
            .background((juice ?? .clear).opacity(juice == nil ? 0 : Flavor.juice).gradient, in: shape)
            .background(.backing, in: shape)
            .glassEffect(.regular, in: shape)
            .glassEffectTransition(.materialize)
    }
}

extension View {
    func glassSurface(in shape: some Shape, juice: Color? = nil) -> some View {
        modifier(GlassSurface(shape: shape, juice: juice))
    }

    /// A card in the panel. Its content sits `Space.xs` from the edge, so that rows are concentric with it.
    func glassCard(_ id: String, in namespace: Namespace.ID, juice: Color? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: BrandTheme.Radius.card)
        return padding(BrandTheme.Space.xs)
            // Content that is still growing must not stick out.
            .clipShape(shape)
            .glassSurface(in: shape, juice: juice)
            .glassEffectID(id, in: namespace)
    }
}

/// A button that floats on its own, next to the cards. `.buttonStyle(.glass)` is not readable enough out there.
struct GlassCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BrandTheme.Typeface.label)
            .padding(.horizontal, BrandTheme.Space.s)
            .frame(height: BrandTheme.Size.compactRow)
            .pointerFeedback(in: .capsule, isPressed: configuration.isPressed)
            .glassSurface(in: .capsule)
    }
}

extension ButtonStyle where Self == GlassCapsuleButtonStyle {
    static var glassCapsule: GlassCapsuleButtonStyle { .init() }
}
