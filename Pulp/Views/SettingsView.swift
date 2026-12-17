import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let settings: AppSettings

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings(settings: settings) }
            Tab("Notifications", systemImage: "bell.badge") { AlertSettings(settings: settings) }
            Tab("About", systemImage: "info.circle") { AboutView() }
        }
        .scenePadding()
        .frame(width: BrandTheme.Size.settings.width, height: BrandTheme.Size.settings.height)
    }
}

private struct GeneralSettings: View {
    @Bindable var settings: AppSettings
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Launch at Login", isOn: $launchesAtLogin)
                if let loginError {
                    // Usually, somebody switched Pulp off there. macOS itself only says that it wasn't permitted.
                    Text("That didn’t work. Check Login Items in System Settings. (\(loginError))")
                        .font(BrandTheme.Typeface.caption)
                        .foregroundStyle(.textError)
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
        .onChange(of: launchesAtLogin) { _, isOn in
            guard isOn != (SMAppService.mainApp.status == .enabled) else { return }
            do {
                if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                loginError = nil
            } catch {
                loginError = error.localizedDescription
                launchesAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }
}

private struct AlertSettings: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                threshold("Low Battery Alert", $settings.rules.low, Array(stride(from: 10, through: 50, by: 5)))
                threshold("Charge Limit Alert", $settings.rules.chargeLimit, Array(stride(from: 70, through: 95, by: 5)))
                threshold("Low Device Alert", $settings.rules.deviceLow, Array(stride(from: 10, through: 50, by: 5)))
            }
            Section {
                Toggle("Show Pop-Up", isOn: $settings.showsPopUp)
                Picker("Position", selection: $settings.popUpPosition) {
                    ForEach(PopUpPosition.allCases, id: \.self) { Text($0.title) }
                }
                .disabled(!settings.showsPopUp)
                Toggle("Send to Notification Center", isOn: $settings.sendsNotifications)
                Toggle("Sound Effects", isOn: $settings.playsSounds)
            }
        }
        .formStyle(.grouped)
        .sensoryFeedback(.alignment, trigger: settings.rules)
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
            Text("Based on BatteryBoi by Joe Barbour. Free software under the GPL-3.0 license.")
                .font(BrandTheme.Typeface.detail)
                .multilineTextAlignment(.center)
                .foregroundStyle(.textSecondary)
                .frame(maxWidth: BrandTheme.Size.panel.width)
                .padding(.vertical, BrandTheme.Space.l)
            HStack {
                Link("Source Code", destination: URL(string: "https://github.com/marspater/Pulp")!)
                Link("BatteryBoi", destination: URL(string: "https://github.com/thebarbican19/BatteryBoi")!)
            }
            .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
