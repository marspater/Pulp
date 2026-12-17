import SwiftUI

/// The only place that puts Liquid Glass on screen: glass, then `backing`, then juice, then content.
/// Side by side in one `GlassEffectContainer`, never glass on glass.
private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    let juice: Color?
    let isInteractive: Bool

    func body(content: Content) -> some View {
        content
            // Not `Glass.tint`, which disappears whenever the window isn't key.
            .background((juice ?? .clear).opacity(juice == nil ? 0 : Flavor.juice).gradient, in: shape)
            .background(.backing, in: shape)
            .glassEffect(.regular.interactive(isInteractive), in: shape)
            .glassEffectTransition(.materialize)
    }
}

extension View {
    func glassSurface(in shape: some Shape, juice: Color? = nil, isInteractive: Bool = false) -> some View {
        modifier(GlassSurface(shape: shape, juice: juice, isInteractive: isInteractive))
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
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BrandTheme.Typeface.value)
            .padding(.horizontal, BrandTheme.Space.s)
            .frame(height: BrandTheme.Size.compactRow)
            .opacity(isEnabled ? 1 : BrandTheme.disabledOpacity)
            .contentShape([.interaction, .focusEffect], .capsule)
            // Interactive glass brings its own hover and press.
            .glassSurface(in: .capsule, isInteractive: isEnabled)
    }
}

extension ButtonStyle where Self == GlassCapsuleButtonStyle {
    static var glassCapsule: GlassCapsuleButtonStyle { .init() }
}
