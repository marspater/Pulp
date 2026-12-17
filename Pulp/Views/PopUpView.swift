import SwiftUI

struct PopUpView: View {
    let model: AppModel
    let state: PopUpState
    let onClick: () -> Void

    var body: some View {
        ZStack {
            if state.isShown {
                SweepReader(Sweep(flavor, reach: PopUpButtonStyle.reach)) { sweep in
                    Button(action: onClick) { content(sweep) }
                        .buttonStyle(PopUpButtonStyle(isExpanded: state.isExpanded, sweep: sweep))
                }
                .transition(.juicy)
            }
        }
        .sensoryFeedback(.levelChange, trigger: state.count)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(_ sweep: Sweep) -> some View {
        HStack(spacing: BrandTheme.Space.s) {
            icon(sweep)
                .reacts(Reaction(state.event), trigger: state.count)
            if state.isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    Text(state.event.title(model.snapshot))
                        .font(BrandTheme.Typeface.headline)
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
                        .number(.level)
                        .contentTransition(.numericText(value: Double(level)))
                        .transition(.opacity)
                }
            }
        }
    }

    @ViewBuilder private func icon(_ sweep: Sweep) -> some View {
        if state.event == .overheating {
            Image(systemName: "thermometer.sun.fill")
                .font(BrandTheme.Typeface.symbol)
                .foregroundStyle(Flavor.grapefruit.rind.gradient)
                .frame(width: BrandTheme.Size.popUpRing, height: BrandTheme.Size.popUpRing)
                .accessibilityHidden(true)
        } else {
            CitrusRing(level: drains ? 100 : level, sweep: sweep, diameter: BrandTheme.Size.popUpRing)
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

    /// A low battery starts full of light, which then sinks to what is left.
    /// Theatrical, but so is 5% at the airport.
    private var drains: Bool {
        switch state.event {
        case .low, .deviceLow: !state.isRevealed
        default: false
        }
    }

    private var flavor: Flavor {
        switch state.event {
        case .pluggedIn: state.isRevealed ? .lime : model.batteryFlavor
        case .unplugged: state.isRevealed ? model.batteryFlavor : .lime
        case .full, .chargeLimit: .lime
        case .low, .deviceLow: state.isRevealed ? .grapefruit : .tangerine
        case .overheating: .grapefruit
        }
    }
}
