import SwiftUI

struct PopUpView: View {
    let model: AppModel
    let state: PopUpState
    let onClick: () -> Void

    @Namespace private var glass

    var body: some View {
        GlassEffectContainer {
            if state.isShown {
                HStack(spacing: BrandTheme.Space.medium) {
                    icon
                        .reacts(Reaction(state.event), trigger: state.count)
                    if state.isExpanded {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.event.title(model.snapshot))
                                .font(BrandTheme.Typeface.title)
                                .lineLimit(1)
                            Text(state.event.message(model.snapshot))
                                .font(BrandTheme.Typeface.caption)
                                .foregroundStyle(.primary.opacity(0.75))
                                .lineLimit(2)
                        }
                        .contentTransition(.numericText())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .transition(MotionTokens.isReduced ? .opacity : AnyTransition(.blurReplace))
                        if let level, !titleHasLevel {
                            Text("\(level)%")
                                .font(.system(.title2, design: .rounded, weight: .bold))
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(level)))
                                .transition(.opacity)
                        }
                    }
                }
                .padding(12)
                .padding(.trailing, state.isExpanded ? 12 : 0)
                .frame(width: state.isExpanded ? 350 : 84, height: 84)
                .contentShape(.capsule)
                .onTapGesture(perform: onClick)
                // On the glass, not in it: glass ignores its tint in a window that is never key.
                .background(flavor.rind.opacity(0.22).gradient, in: .capsule)
                .glassEffect(.regular.interactive(), in: .capsule)
                .glassEffectID("drop", in: glass)
                .glassEffectTransition(.materialize)
                .transition(.juicy)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
            }
        }
        .sensoryFeedback(.levelChange, trigger: state.count)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var icon: some View {
        if state.event == .overheating {
            Image(systemName: "thermometer.sun.fill")
                .font(.system(size: 34))
                .foregroundStyle(Flavor.strawberry.rind.gradient)
                .frame(width: 60, height: 60)
        } else {
            CitrusRing(level: level, flavor: flavor, isCharging: state.event == .pluggedIn, diameter: 60)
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
