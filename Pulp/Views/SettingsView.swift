import ServiceManagement
import SwiftUI
import UserNotifications

struct SettingsView: View {
    let settings: AppSettings

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings(settings: settings) }
            Tab("Notifications", systemImage: "bell.badge") { AlertSettings(settings: settings) }
            Tab("About", systemImage: "info.circle") { AboutView() }
        }
        .frame(width: BrandTheme.Size.settings.width, height: BrandTheme.Size.settings.height)
    }
}

private struct GeneralSettings: View {
    @Bindable var settings: AppSettings
    @Environment(\.appearsActive) private var appearsActive
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: LocalizedStringResource?
    @State private var iconFailure: AppIconFailure?
    @State private var tapped: AppIconChoice?
    @State private var taps = 0

    var body: some View {
        Form {
            Section {
                HStack(spacing: BrandTheme.Space.s) {
                    ForEach(AppIconChoice.allCases, id: \.self) { choice in
                        // Only takes the choice once it's on disk, so the tiles never show an icon the app doesn't wear.
                        Button {
                            iconFailure = choice.apply()
                            if iconFailure == nil { settings.appIcon = choice }
                            tapped = choice
                            taps += 1
                        } label: {
                            VStack(spacing: BrandTheme.Space.xxs) {
                                choice.image.map {
                                    Image(nsImage: $0).resizable()
                                        .frame(width: BrandTheme.Size.appIcon, height: BrandTheme.Size.appIcon)
                                        .reacts(tapped == choice ? (iconFailure != nil ? .shiver : .splash) : nil, trigger: taps)
                                        .accessibilityHidden(true)
                                }
                                Text(choice.title).font(BrandTheme.Typeface.caption).multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(IconTileStyle(isSelected: settings.appIcon == choice))
                        .accessibilityAddTraits(settings.appIcon == choice ? .isSelected : [])
                    }
                }
                // Equal tiles, even when one name needs two lines.
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("App Icon")
                if let iconFailure {
                    Text(iconFailure.message)
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textError)
                }
            }
            Section {
                Toggle("Launch at Login", isOn: $launchesAtLogin)
                if let loginProblem {
                    Text(loginProblem)
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textError)
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Section {
                Picker("Menu Bar Icon", selection: $settings.menuBarStyle) {
                    ForEach(MenuBarStyle.allCases, id: \.self) { Text($0.title) }
                }
            } footer: {
                if settings.menuBarStyle == .hidden { Text("Open Pulp again to get to the panel.") }
            }
            Section {
                Toggle("Show Bluetooth Devices", isOn: $settings.showsDevices)
            }
            if Voice.hasJokes {
                Section {
                    Toggle(String("Keep It Serious"), isOn: $settings.isSerious)
                } footer: {
                    Text(verbatim: settings.isSerious ? "Very well. The fruit stays, though." : "Swaps the puns for plain macOS words.")
                }
            }
        }
        .formStyle(.grouped)
        .sensoryFeedback(.alignment, trigger: settings.menuBarStyle)
        // Login Items can change behind this window's back, in System Settings.
        .onChange(of: appearsActive, initial: true) {
            guard appearsActive else { return }
            launchesAtLogin = SMAppService.mainApp.status == .enabled
            loginProblem = nil
        }
        .onChange(of: launchesAtLogin) { _, isOn in setLaunchesAtLogin(isOn) }
    }

    private func setLaunchesAtLogin(_ isOn: Bool) {
        guard isOn != (SMAppService.mainApp.status == .enabled) else { return }
        var failed = false
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            failed = true
        }
        let status = SMAppService.mainApp.status
        // macOS only ever says "not permitted". Either Pulp was switched off there, or it is remembering an older copy,
        // and only taking it off the list clears that.
        loginProblem = if isOn, status == .requiresApproval {
            "Allow Pulp in System Settings → General → Login Items."
        } else if failed {
            "That didn’t work. Remove Pulp in System Settings → General → Login Items, then try again."
        } else {
            nil
        }
        if loginProblem != nil { launchesAtLogin = status == .enabled }
    }
}

/// One app icon to choose. Hover and press like every other button, with a ring around the one the app wears.
private struct IconTileStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: BrandTheme.Radius.row)
        configuration.label
            .padding(BrandTheme.Space.xs)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background { if isSelected { shape.fill(.rowSelection) } }
            .overlay { if isSelected { shape.strokeBorder(.tint, lineWidth: BrandTheme.Size.selectionRing) } }
            .pointerFeedback(in: shape, isPressed: configuration.isPressed)
    }
}

private struct AlertSettings: View {
    @Bindable var settings: AppSettings
    @Environment(\.appearsActive) private var appearsActive
    @State private var permission: UNAuthorizationStatus?

    var body: some View {
        Form {
            Section {
                threshold("Low Battery Alert", $settings.rules.low, Array(stride(from: 10, through: 50, by: 5)))
                threshold("Charge Limit Alert", $settings.rules.chargeLimit, Array(stride(from: 70, through: 95, by: 5)))
                threshold("Low Device Alert", $settings.rules.deviceLow, Array(stride(from: 10, through: 50, by: 5)))
                    .disabled(!settings.showsDevices)
            }
            Section {
                Toggle("Show Pop-Up", isOn: $settings.showsPopUp)
                Picker("Position", selection: $settings.popUpPosition) {
                    ForEach(PopUpPosition.allCases, id: \.self) { Text($0.title) }
                }
                .disabled(!settings.showsPopUp)
                Toggle("Send to Notification Center", isOn: $settings.sendsNotifications)
                if settings.sendsNotifications, let blocked {
                    Text(blocked)
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textError)
                }
                Toggle("Sound Effects", isOn: $settings.playsSounds)
            }
        }
        .formStyle(.grouped)
        .sensoryFeedback(.alignment, trigger: settings.rules)
        // Permission changes in System Settings, so it looks again whenever this window comes back.
        .task(id: appearsActive) {
            permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
    }

    /// Why notifications don't arrive the way the switches promise.
    private var blocked: LocalizedStringResource? {
        switch permission {
        case .denied: "Allow notifications for Pulp in System Settings."
        // Granted quietly, to go next to the pop-up. Without one that isn't enough, and macOS won't ask again.
        case .provisional where !settings.showsPopUp: "Allow notification banners for Pulp in System Settings."
        default: nil
        }
    }

    private func threshold(_ title: LocalizedStringKey, _ value: Binding<Int>, _ options: [Int]) -> some View {
        Picker(title, selection: value) {
            Text("Disabled").tag(0)
            ForEach(options, id: \.self) { Text($0.percent).tag($0) }
        }
    }
}

private struct AboutView: View {
    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            CitrusRing(level: 100, flavor: .tangerine, diameter: BrandTheme.Size.heroRing)
                .padding(.bottom, BrandTheme.Space.s)
            Text(verbatim: "Pulp").font(BrandTheme.Typeface.wordmark)
            Text("Version \(version)")
                .font(BrandTheme.Typeface.detail)
                .foregroundStyle(.textSecondary)
            Text("Free software under the GPL-3.0 license.")
                .font(BrandTheme.Typeface.detail)
                .multilineTextAlignment(.center)
                .foregroundStyle(.textSecondary)
                .frame(maxWidth: BrandTheme.Size.panel.width)
                .padding(.vertical, BrandTheme.Space.l)
            Link("Source Code", destination: URL(string: "https://github.com/marspater/Pulp")!)
                .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
