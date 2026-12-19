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
                .transition(.juicy())
            }
        }
        .sensoryFeedback(.levelChange, trigger: state.count)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(_ sweep: Sweep) -> some View {
        HStack(spacing: BrandTheme.Space.s) {
            // In a stack of its own, so an icon on its way out doesn't take a second place in the row.
            ZStack { icon(sweep) }
                .reacts(Reaction(state.event), trigger: state.count)
            if state.isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(BrandTheme.Typeface.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .accessibilityLabel(Voice.serious.title(state.event, model.snapshot))
                    Text(message)
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(2)
                        .accessibilityLabel(String(Voice.serious.message(state.event, model.snapshot).characters))
                }
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(MotionTokens.isReduced ? .opacity : AnyTransition(.blurReplace))
                if let level, !title.contains(level.percent), !String(message.characters).contains(level.percent) {
                    Text(level.percent, number: .level)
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

    private var title: String { model.settings.voice.title(state.event, model.snapshot) }

    private var message: AttributedString { model.settings.voice.message(state.event, model.snapshot) }

    private var level: Int? { state.event == .overheating ? nil : state.event.level ?? model.snapshot?.level }

    /// A low battery starts full of light, which then sinks to what is left.
    /// Theatrical, but so is 5% at the airport.
    private var drains: Bool {
        switch state.event {
        case .low, .deviceLow: !state.isRevealed
        default: false
        }
    }

    private var flavor: Flavor {
        // A pop-up that was already open shows the last event's fruit. Going back to an even older one would only flicker.
        let isRevealed = state.isRevealed || state.count > 1
        return switch state.event {
        case .pluggedIn: isRevealed ? .lime : model.batteryFlavor
        case .unplugged: isRevealed ? model.batteryFlavor : .lime
        case .full, .chargeLimit: .lime
        case .low, .deviceLow: isRevealed ? .grapefruit : .tangerine
        case .overheating: .grapefruit
        }
    }
}
