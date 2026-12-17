import SwiftUI

struct PopUpView: View {
    let model: AppModel
    let state: PopUpState
    let onClick: () -> Void

    var body: some View {
        GlassEffectContainer {
            if state.isShown {
                Button(action: onClick) { content }
                    .buttonStyle(PopUpButtonStyle(isExpanded: state.isExpanded, juice: flavor.rind))
                    .transition(.juicy)
            }
        }
        .sensoryFeedback(.levelChange, trigger: state.count)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        HStack(spacing: BrandTheme.Space.s) {
            icon
                .reacts(Reaction(state.event), trigger: state.count)
            if state.isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    Text(state.event.title(model.snapshot))
                        .font(BrandTheme.Typeface.title)
                        .lineLimit(1)
                    Text(state.event.message(model.snapshot))
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(2)
                }
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(MotionTokens.isReduced ? .opacity : AnyTransition(.blurReplace))
                if let level, !titleHasLevel {
                    Text("\(level)%")
                        .font(BrandTheme.Typeface.level)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(level)))
                        .transition(.opacity)
                }
            }
        }
    }

    @ViewBuilder private var icon: some View {
        if state.event == .overheating {
            Image(systemName: "thermometer.sun.fill")
                .font(BrandTheme.Typeface.symbol)
                .foregroundStyle(Flavor.strawberry.rind.gradient)
                .frame(width: BrandTheme.Size.popUpRing, height: BrandTheme.Size.popUpRing)
                .accessibilityHidden(true)
        } else {
            CitrusRing(level: level, flavor: flavor, isCharging: state.event == .pluggedIn,
                       diameter: BrandTheme.Size.popUpRing)
        }
    }

    private var titleHasLevel: Bool {
        switch state.event {
        case .low, .chargeLimit: true
        default: false
        }
    }

    private var level: Int? {
        switch state.event {
        case .deviceLow(_, let level): level
        case .overheating: nil
        default: model.snapshot?.level
        }
    }

    private var flavor: Flavor {
        switch state.event {
        case .pluggedIn, .full, .chargeLimit: .lime
        case .unplugged: .tangerine
        case .low, .overheating, .deviceLow: .strawberry
        }
    }
}
