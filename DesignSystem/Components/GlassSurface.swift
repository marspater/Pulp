import SwiftUI

/// The only place that puts Liquid Glass on screen: glass, then `backing`, then juice, then content.
/// Each window has one piece of glass, and nothing inside it is glass again.
private struct GlassSurface<S: Shape, Juice: View>: ViewModifier {
    let shape: S
    let juice: Juice

    func body(content: Content) -> some View {
        content
            // Not `Glass.tint`, which disappears whenever the window isn't key.
            .background { juice.clipShape(shape) }
            .background(.backing, in: shape)
            .glassEffect(.regular, in: shape)
            .glassEffectTransition(.materialize)
    }
}

extension View {
    func glassSurface(in shape: some Shape, juice: some View) -> some View {
        modifier(GlassSurface(shape: shape, juice: juice))
    }

    /// The whole panel. Its content sits `Space.xs` from the edge, so that rows are concentric with it.
    /// The juice belongs to the fruit at the top and fades out below it. `beak` is the x of its tip, see `Shell`.
    func glassShell(juice: Color, beak: CGFloat? = nil) -> some View {
        let shape = Shell(beak: beak), juice = juice.opacity(Flavor.juice)
        return padding(BrandTheme.Space.xs)
            .padding(.top, beak == nil ? 0 : BrandTheme.Size.beak.height)
            // Content that is still growing must not stick out.
            .clipShape(shape)
            .glassSurface(in: shape, juice: LinearGradient(colors: [juice, juice, juice.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: BrandTheme.Size.juice)
                .frame(maxHeight: .infinity, alignment: .top))
    }
}

/// The outline of the panel: a rounded rectangle, with a beak on top that points up at the menu bar icon.
/// One outline, so glass, juice and edge highlight run over the beak without a seam. The beak takes the top
/// `Size.beak.height` of the rectangle, because glass and juice only reach as far as the view's bounds.
nonisolated struct Shell: Shape {
    /// The tip, from the left edge. Nil draws a plain rounded rectangle.
    var beak: CGFloat?

    func path(in rect: CGRect) -> Path {
        let corners = RoundedRectangle(cornerRadius: BrandTheme.Radius.shell)
        guard let beak else { return corners.path(in: rect) }
        let size = BrandTheme.Size.beak, half = size.width / 2
        let body = CGRect(x: rect.minX, y: rect.minY + size.height, width: rect.width, height: rect.height - size.height)
        let tip = CGPoint(x: rect.minX + beak, y: rect.minY), base = body.minY
        // Level at both ends and at the tip: concave shoulders flow out of the edge into a round tip.
        var bump = Path()
        bump.move(to: CGPoint(x: tip.x - half, y: base))
        bump.addCurve(to: tip, control1: CGPoint(x: tip.x - half / 2, y: base), control2: CGPoint(x: tip.x - half / 5, y: tip.y))
        bump.addCurve(to: CGPoint(x: tip.x + half, y: base), control1: CGPoint(x: tip.x + half / 5, y: tip.y),
                      control2: CGPoint(x: tip.x + half / 2, y: base))
        // Down into the body, so the union has nothing to stitch.
        bump.addLine(to: CGPoint(x: tip.x + half, y: base + size.height))
        bump.addLine(to: CGPoint(x: tip.x - half, y: base + size.height))
        bump.closeSubpath()
        return corners.path(in: body).union(bump)
    }

    /// Where the tip goes for an icon `x` points from the left edge of a panel `width` wide.
    /// Nil once the beak would run into a corner. Continuous corners curve on past their radius, hence the extra `Space.m`.
    static func beak(at x: CGFloat, in width: CGFloat) -> CGFloat? {
        let margin = BrandTheme.Radius.shell + BrandTheme.Space.m + BrandTheme.Size.beak.width / 2
        return x >= margin && x <= width - margin ? x : nil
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
