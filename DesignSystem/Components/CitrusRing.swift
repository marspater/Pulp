import SwiftUI

/// Ten citrus segments, each worth 10%. The last one fills from the centre outwards.
nonisolated struct CitrusSegments: Shape {
    var level: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let inset = min(rect.width, rect.height) * 0.12
        let radius = min(rect.width, rect.height) / 2 - inset
        var path = Path()
        for index in 0..<10 {
            let fill = min(max(level / 10 - Double(index), 0), 1)
            guard fill > 0.01 else { continue }
            let start = Angle.degrees(Double(index) * 36 - 90)
            let middle = start + .degrees(18)
            // Moving each wedge outwards along its middle leaves an even gap between neighbours.
            let apex = CGPoint(x: center.x + cos(middle.radians) * inset, y: center.y + sin(middle.radians) * inset)
            path.move(to: apex)
            path.addArc(center: apex, radius: radius * fill, startAngle: start, endAngle: start + .degrees(36),
                        clockwise: false)
            path.closeSubpath()
        }
        return path
    }
}

/// The battery level as a slice of fruit with light behind it.
struct CitrusRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var level: Int?
    var sweep: Sweep
    var diameter: CGFloat

    init(level: Int?, sweep: Sweep, diameter: CGFloat) {
        self.level = level
        self.sweep = sweep
        self.diameter = diameter
    }

    init(level: Int?, flavor: Flavor, diameter: CGFloat) {
        self.init(level: level, sweep: Sweep(flavor), diameter: diameter)
    }

    var body: some View {
        ZStack {
            Group {
                // Cells would only be noise in a small one.
                if diameter > BrandTheme.Size.icon {
                    Slice(level: Double(level ?? 0), position: sweep.position, sweep: sweep)
                } else {
                    flat
                }
            }
            // With a new identity, the old slice fades into the new one instead of moving.
            .id(reduceMotion ? [level, sweep.count] : [])
            .transition(.opacity)
        }
        .frame(width: diameter, height: diameter)
        .animation(MotionTokens.pour, value: level)
        .accessibilityHidden(true)
    }

    private var flat: some View {
        ZStack {
            Circle().strokeBorder(sweep.new.rind, lineWidth: diameter * 0.06)
            segments(100).compositingGroup().opacity(0.2)
            segments(Double(level ?? 0))
        }
        .animation(MotionTokens.morph, value: sweep.new)
    }

    private func segments(_ level: Double) -> some View {
        let shape = CitrusSegments(level: level)
        // The stroke rounds the corners of the wedges.
        let juice = RadialGradient(colors: [sweep.new.flesh, sweep.new.rind], center: .center,
                                   startRadius: diameter * 0.08, endRadius: diameter * 0.5)
        return shape.fill(juice)
            .overlay { shape.stroke(juice, style: .init(lineWidth: diameter * 0.035, lineJoin: .round)) }
            .padding(diameter * 0.085)
    }
}

/// The fruit itself. It is only drawn again when one of its values changes.
private struct Slice: View, Animatable {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    var level: Double
    var position: Double
    let sweep: Sweep

    var animatableData: AnimatablePair<Double, Double> {
        get { .init(level, position) }
        set { (level, position) = (newValue.first, newValue.second) }
    }

    var body: some View {
        Rectangle().fill(Citrus.slice(
            level: level, front: sweep.front(at: position), sweep: sweep, isDark: colorScheme == .dark, scale: displayScale))
    }
}

/// `Citrus.metal` from Swift.
nonisolated enum Citrus {
    private final class BundleToken {}
    private static let library = ShaderLibrary.bundle(Bundle(for: BundleToken.self))

    static func slice(level: Double, front: Double, sweep: Sweep, isDark: Bool, scale: CGFloat) -> Shader {
        library.citrus(
            .boundingRect, .float(scale), .float(level / 100), .float(isDark ? 1 : 0), .float(front),
            .float(sweep.isInward ? 1 : 0), .color(sweep.new.flesh), .color(sweep.new.rind),
            .color(sweep.old.flesh), .color(sweep.old.rind))
    }

    static func ripple(_ sweep: Sweep, at position: Double, radius: CGFloat, spreads: Bool) -> Shader {
        library.ripple(
            .boundingRect, .float(radius), .float(sweep.front(at: position)), .float(sweep.progress(at: position)),
            .float(spreads ? 1 : 0), .float(Flavor.juice), .float(Flavor.crest),
            .color(sweep.new.flesh), .color(sweep.new.rind), .color(sweep.old.rind))
    }

    /// Compiles what is needed later, so that the first pop-up doesn't stutter.
    static func prepare() async throws {
        let sweep = Sweep(.tangerine)
        try await slice(level: 0, front: 0, sweep: sweep, isDark: true, scale: 2).compile(as: .shapeStyle)
        try await ripple(sweep, at: 0, radius: 1, spreads: true).compile(as: .shapeStyle)
    }
}
