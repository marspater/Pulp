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

/// The battery level as a slice of fruit.
struct CitrusRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var level: Int?
    var flavor: Flavor
    var isCharging = false
    var diameter: CGFloat

    var body: some View {
        let detailed = diameter > 40
        ZStack {
            Circle()
                .strokeBorder(flavor.rind, lineWidth: diameter * 0.06)
            segments(100)
                .compositingGroup()
                .opacity(0.2)
            segments(Double(level ?? 0))
                .overlay {
                    if isCharging, detailed, !reduceMotion { Sheen().mask { segments(Double(level ?? 0)) } }
                }
                // A new identity per level makes the old slice fade into the new one instead of growing.
                .id(reduceMotion ? level : nil)
                .transition(.opacity)
        }
        .frame(width: diameter, height: diameter)
        .animation(MotionTokens.pour, value: level)
        .animation(MotionTokens.morph, value: flavor)
        .accessibilityHidden(true)
    }

    private func segments(_ level: Double) -> some View {
        let shape = CitrusSegments(level: level)
        // The stroke rounds the corners of the wedges.
        let juice = RadialGradient(colors: [flavor.flesh, flavor.rind], center: .center,
                                   startRadius: diameter * 0.08, endRadius: diameter * 0.5)
        return shape.fill(juice)
            .overlay { shape.stroke(juice, style: .init(lineWidth: diameter * 0.035, lineJoin: .round)) }
            .padding(diameter * 0.085)
    }
}

/// A glint that runs around the fruit and rests in between. It only exists while charging in an open window.
private struct Sheen: View {
    var body: some View {
        AngularGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .white.opacity(0.75), location: 0.12),
            .init(color: .clear, location: 0.24),
        ], center: .center)
        .phaseAnimator([0.0, 1.0]) { view, phase in
            view.rotationEffect(.degrees(phase * 360 - 90)).opacity(phase == 0 ? 0 : 1)
        } animation: { phase in
            phase == 0 ? .easeOut(duration: 0.3) : .easeInOut(duration: 1.8).delay(1.4)
        }
    }
}

#Preview {
    HStack(spacing: 20) {
        CitrusRing(level: 64, flavor: .tangerine, diameter: 110)
        CitrusRing(level: 47, flavor: .lime, isCharging: true, diameter: 110)
        CitrusRing(level: 88, flavor: .lemon, diameter: 110)
        CitrusRing(level: 9, flavor: .strawberry, diameter: 110)
        CitrusRing(level: 64, flavor: .tangerine, diameter: 24)
    }
    .padding(30)
}
