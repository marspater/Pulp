import SwiftUI

/// The only place that puts Liquid Glass on screen: glass, then `backing`, then juice, then content.
/// Each window has one piece of glass, and nothing inside it is glass again.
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

    /// The whole panel. Its content sits `Space.xs` from the edge, so that rows are concentric with it.
    /// The juice belongs to the fruit at the top and fades out below it.
    func glassShell(juice: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: BrandTheme.Radius.shell)
        return padding(BrandTheme.Space.xs)
            .background(alignment: .top) {
                LinearGradient(colors: [juice.opacity(Flavor.juice), juice.opacity(Flavor.juice), juice.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: BrandTheme.Size.juice)
            }
            // Content that is still growing must not stick out.
            .clipShape(shape)
            .glassSurface(in: shape)
    }
}

/// Between the sections of the shell.
struct SectionDivider: View {
    var body: some View {
        Divider()
            .padding(.horizontal, BrandTheme.Space.xs)
            .padding(.vertical, BrandTheme.Space.xs)
    }
}
