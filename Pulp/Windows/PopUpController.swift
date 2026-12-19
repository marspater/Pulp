import AppKit
import SwiftUI

@Observable
final class PopUpState {
    var event: PowerEvent
    var count = 0
    var isShown = false
    var isExpanded = false
    /// Until then, the fruit still looks like it did before the event.
    var isRevealed = false

    init(event: PowerEvent) { self.event = event }
}

/// The pop-up that reacts to plugging in, unplugging, low and full. A drop of glass that opens into a capsule.
final class PopUpController {
    private let model: AppModel
    private let onClick: (PowerEvent) -> Void
    private let panel = GlassPanel(size: BrandTheme.Size.popUp.withRoomForShadow, acceptsKey: false)
    private var state: PopUpState?
    private var timeline: Task<Void, Never>?

    init(model: AppModel, onClick: @escaping (PowerEvent) -> Void) {
        self.model = model
        self.onClick = onClick
    }

    func show(_ event: PowerEvent) {
        speak(event)
        let state: PopUpState
        if let current = self.state {
            // Already on screen: change in place instead of starting over.
            state = current
            withAnimation(MotionTokens.morph) { state.event = event }
            state.isRevealed = false
            // Not before the icon is on screen, or it would be born having reacted already.
            if state.count > 0 { state.count += 1 }
        } else {
            guard let frame = frame() else { return }
            state = PopUpState(event: event)
            self.state = state
            panel.setFrame(frame, display: false)
            panel.present(PopUpView(model: model, state: state) { [weak self] in
                self?.hide()
                self?.onClick(state.event)
            })
        }
        timeline?.cancel()
        timeline = Task {
            do {
                withAnimation(MotionTokens.arrive) { state.isShown = true }
                if state.isExpanded {
                    // Long enough for the fruit to fill up, in case it is about to drain.
                    try await pause(.milliseconds(600))
                } else {
                    try await pause(.milliseconds(320))
                    if state.count == 0 { state.count = 1 }
                    withAnimation(MotionTokens.arrive) { state.isExpanded = true }
                    try await pause(.milliseconds(200))
                }
                state.isRevealed = true
                try await pause(.seconds(4.3))
                withAnimation(MotionTokens.leave) { state.isExpanded = false }
                try await pause(.milliseconds(240))
                withAnimation(MotionTokens.leave) { state.isShown = false }
                try await pause(.milliseconds(320))
                tearDown()
            } catch {}
        }
    }

    /// The pop-up never takes focus, so VoiceOver has to be told.
    private func speak(_ event: PowerEvent) {
        let title = Voice.serious.title(event, model.snapshot)
        var words = "\(title). \(String(Voice.serious.message(event, model.snapshot).characters))"
        if event != .overheating, let level = (event.level ?? model.snapshot?.level)?.percent, !words.contains(level) {
            words += " \(level)"
        }
        var announcement = AttributedString(words)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// A display came, went or changed, and a pop-up left where it was could be half off it.
    func screensChanged() {
        guard state != nil else { return }
        // It stays on its own display. `main` follows the keyboard, which may have wandered off.
        let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        if let frame = frame(on: NSScreen.screens.first { $0.frame.contains(center) }) { panel.setFrame(frame, display: true) }
    }

    /// A sleep that had already ended when a newer event cancelled its timeline doesn't throw by itself.
    private func pause(_ duration: Duration) async throws {
        try await Task.sleep(for: duration)
        try Task.checkCancellation()
    }

    func hide() {
        timeline?.cancel()
        tearDown()
    }

    private func tearDown() {
        panel.tearDown()
        state = nil
    }

    private func frame(on screen: NSScreen? = nil) -> NSRect? {
        guard let bounds = (screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return nil }
        let size = panel.frame.size
        let x = switch model.settings.popUpPosition {
        case .topLeft, .bottomLeft: bounds.minX
        case .top: bounds.midX - size.width / 2
        case .topRight, .bottomRight: bounds.maxX - size.width
        }
        let y = switch model.settings.popUpPosition {
        case .topLeft, .top, .topRight: bounds.maxY - size.height
        case .bottomLeft, .bottomRight: bounds.minY
        }
        return NSRect(origin: NSPoint(x: x.rounded(), y: y.rounded()), size: size)
    }
}
