import AppKit
import Observation
import SwiftUI

@Observable
final class Presence {
    var isShown = false
    var showsDetails = false
}

/// The menu bar item and its panel.
///
/// Uses the expanded interface session that macOS 27 added for status items with their own window: the system
/// decides when to open and close, so keyboard navigation and menu tracking behave like a real menu.
final class StatusItemController: NSObject, NSStatusItemExpandedInterfaceDelegate {
    private let model: AppModel
    private let openSettings: () -> Void
    private let onOpen: () -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panel = GlassPanel(
        size: BrandTheme.Size.panel.withRoomForShadow, acceptsKey: true)
    private var presence = Presence()
    private var clickMonitor: Any?
    /// The displays as the panel found them.
    private var displays: [NSRect] = []
    private var isOpenedFromCode = false
    /// When a panel opened from code last closed.
    private var closedFromCode: ContinuousClock.Instant?
    private var glyphTask: Task<Void, Never>?
    private let glyphPlayer = MenuBarGlyph.Player()

    var isOpen: Bool { presence.isShown }

    init(model: AppModel, onOpen: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.model = model
        self.onOpen = onOpen
        self.openSettings = openSettings
        super.init()
        item.autosaveName = "Pulp"
        item.expandedInterfaceDelegate = self
        item.button?.setAccessibilityTitle("Pulp")
        panel.onCancel = { [weak self] in self?.close() }
        glyphTask = Task { [weak self, model] in
            for await (glyph, style) in Observations({ (Self.glyph(for: model), model.settings.menuBarStyle) }) {
                self?.show(glyph, style: style)
            }
        }
    }

    /// Opens the panel from code: a click on a pop-up, or opening the app again while the icon is hidden.
    func open() {
        // Only a real click starts a session. Without one, `close` dismisses directly.
        guard !isOpen else { return }
        isOpenedFromCode = true
        present()
    }

    func close(animated: Bool = true) {
        // Ending the session also calls `dismiss`, but only if the system still considers it running.
        item.expandedInterfaceSession?.cancel()
        dismiss(animated: animated)
        // Without a display to draw on, the end of an animation may never be reported.
        if !animated { panel.tearDown() }
    }

    /// A display came, went or changed. A panel left where it was would hang from nothing.
    func screensChanged() {
        // Also posted when only the brightness headroom changes, so it closes only if it would now be somewhere else.
        guard isOpen, Self.displays != displays else { return }
        close(animated: false)
    }

    private static var displays: [NSRect] { NSScreen.screens.flatMap { [$0.frame, $0.visibleFrame] } }

    // MARK: Expanded interface

    func statusItem(_ statusItem: NSStatusItem, didBegin expandedInterfaceSession: NSStatusItemExpandedInterfaceSession) {
        // A panel opened from code has no session, so a click on the icon both closes it and begins one.
        // That click meant close, whichever of the two arrives first.
        let justClosed = closedFromCode.map { $0.duration(to: .now) < .milliseconds(300) } ?? false
        if isOpen || justClosed {
            expandedInterfaceSession.cancel()
            close()
        } else {
            isOpenedFromCode = false
            present()
        }
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        dismiss(animated: animated)
    }

    private func present() {
        guard let (frame, beak) = frame() else { return }
        onOpen()
        displays = Self.displays
        let presence = Presence()
        self.presence = presence
        panel.setFrame(frame, display: false)
        panel.present(PanelView(model: model, presence: presence, beak: beak) { [weak self] action in
            self?.close()
            switch action {
            case .settings: self?.openSettings()
            case .quit: NSApp.terminate(nil)
            }
        })
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.close()
        }
        withAnimation(MotionTokens.arrive) { presence.isShown = true }
    }

    private func dismiss(animated: Bool) {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        let presence = presence
        guard presence.isShown else { return }
        closedFromCode = isOpenedFromCode ? .now : nil
        withAnimation(animated ? MotionTokens.leave : nil, completionCriteria: .removed) {
            presence.isShown = false
        } completion: { [weak self] in
            // Opened again in the meantime: that panel has its own presence.
            guard let self, self.presence === presence else { return }
            panel.tearDown()
        }
    }

    /// Centred under the icon, on whichever display it was clicked, and where on the glass the beak points up at it.
    /// Nil without any display.
    private func frame() -> (NSRect, beak: CGFloat?)? {
        guard var screen = NSScreen.main ?? NSScreen.screens.first else { return nil }
        var icon: NSRect?
        if item.isVisible, let button = item.button, let window = button.window {
            let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
            // macOS may park an icon it has no room for out of sight. Only one near the top of a display counts.
            let homes = [window.screen].compactMap(\.self) + NSScreen.screens
            if let home = homes.first(where: { ($0.frame.minX..<$0.frame.maxX).contains(rect.midX) && rect.minY > $0.frame.midY }) {
                (screen, icon) = (home, rect)
            }
        }
        var frame = NSRect(origin: .zero, size: panel.frame.size)
        let anchor = icon ?? NSRect(x: screen.visibleFrame.maxX, y: screen.visibleFrame.maxY, width: 0, height: 0)
        frame.origin = NSPoint(
            x: anchor.midX - frame.width / 2,
            y: (min(anchor.minY, screen.visibleFrame.maxY) - BrandTheme.Space.xs - frame.height + BrandTheme.Space.xl).rounded())
        // Only sideways. The window is taller than its content, so its lower edge may leave the screen.
        let sideways = frame.clamped(to: screen.visibleFrame.insetBy(dx: BrandTheme.Space.xs - BrandTheme.Space.xl, dy: 0))
        // Whole points, or the beak and every edge sit between pixels at 1x.
        frame.origin.x = sideways.minX.rounded()
        // The glass starts `Space.xl` inside the window.
        let beak = icon != nil ? Shell.beak(at: anchor.midX - frame.minX - BrandTheme.Space.xl, in: BrandTheme.Size.panel.width) : nil
        // The beak grows up into the gap under the menu bar, so the glass below it stays where it was.
        if beak != nil { frame.origin.y += BrandTheme.Size.beak.height }
        return (frame, beak)
    }

    // MARK: Icon

    private func show(_ glyph: MenuBarGlyph?, style: MenuBarStyle) {
        item.isVisible = style != .hidden
        if let button = item.button { glyphPlayer.show(glyph, on: button, animated: item.isVisible) }
        item.button?.setAccessibilityValue(glyph.map { Voice.spokenLevel($0.level, isPluggedIn: $0.isPluggedIn) })
    }

    private static func glyph(for model: AppModel) -> MenuBarGlyph? {
        guard let snapshot = model.snapshot else { return nil }
        let text: String? = switch model.settings.menuBarStyle {
        case .empty, .hidden: nil
        case .time: snapshot.minutesRemaining.map { Duration.seconds($0 * 60).formatted(.time(pattern: .hourMinute)) }
            ?? "\(snapshot.level)"
        case .cycles: "\(snapshot.metrics.cycleCount ?? snapshot.level)"
        case .percentage: "\(snapshot.level)"
        }
        return MenuBarGlyph(
            level: snapshot.level, text: text, isPluggedIn: snapshot.state.isPluggedIn,
            lowThreshold: model.settings.rules.low)
    }
}
