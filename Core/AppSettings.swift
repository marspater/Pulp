import Foundation
import Observation

enum MenuBarStyle: String, CaseIterable {
    case percentage, time, cycles, empty, hidden

    var title: LocalizedStringResource {
        switch self {
        case .percentage: "Percentage"
        case .time: "Time"
        case .cycles: "Cycle Count"
        case .empty: "Empty"
        case .hidden: "Hidden"
        }
    }
}

enum PopUpPosition: String, CaseIterable {
    case topLeft, top, topRight, bottomLeft, bottomRight

    var title: LocalizedStringResource {
        switch self {
        case .topLeft: "Top Left"
        case .top: "Top"
        case .topRight: "Top Right"
        case .bottomLeft: "Bottom Left"
        case .bottomRight: "Bottom Right"
        }
    }
}

enum AppIconChoice: String, CaseIterable {
    case split, wheel, photo

    var title: LocalizedStringResource {
        switch self {
        case .split: "Split Slice"
        case .wheel: "Flat Wheel"
        case .photo: "Fresh Orange"
        }
    }

    /// The icon in the asset catalog, and what `CFBundleIconName` says while the app wears it.
    var assetName: String {
        switch self {
        case .split: "AppIcon"
        case .wheel: "AppIconWheel"
        case .photo: "AppIconPhoto"
        }
    }

    /// At launch. A rebuild or an update writes `AppIcon` back into the bundle.
    func needsApplying(bundleIconName: String?) -> Bool { bundleIconName != assetName }
}

/// Why the icon stayed as it was. Or, in the last case, why it didn't quite.
enum AppIconFailure {
    case readOnly, unchanged, damaged

    var message: LocalizedStringResource {
        switch self {
        case .readOnly:
            "Pulp’s folder is read-only, so its icon can’t change. Move Pulp to a folder you can write to, such as Applications, and try again."
        case .unchanged: "The icon couldn’t change, and nothing else did either. Try again."
        case .damaged: "Pulp’s signature is damaged, so macOS may refuse to open it next time. Install Pulp again."
        }
    }
}

@Observable
final class AppSettings {
    var appIcon: AppIconChoice { didSet { defaults.set(appIcon.rawValue, forKey: "appIcon") } }
    var menuBarStyle: MenuBarStyle { didSet { defaults.set(menuBarStyle.rawValue, forKey: "menuBarStyle") } }
    var popUpPosition: PopUpPosition { didSet { defaults.set(popUpPosition.rawValue, forKey: "popUpPosition") } }
    var showsPopUp: Bool { didSet { defaults.set(showsPopUp, forKey: "showsPopUp") } }
    var sendsNotifications: Bool { didSet { defaults.set(sendsNotifications, forKey: "sendsNotifications") } }
    var playsSounds: Bool { didSet { defaults.set(playsSounds, forKey: "playsSounds") } }
    /// Off until asked for, because turning it on makes macOS ask for Bluetooth access.
    var showsDevices: Bool { didSet { defaults.set(showsDevices, forKey: "showsDevices") } }
    /// Back to the words macOS would use. Off by default, because where is the fun in that.
    var isSerious: Bool { didSet { defaults.set(isSerious, forKey: "isSerious") } }
    /// How many low battery warnings there were. Survives a restart, or every morning would start with the same joke.
    var quip: Int { didSet { defaults.set(quip, forKey: "quip") } }
    var rules: AlertRules {
        didSet {
            defaults.set(rules.low, forKey: "lowThreshold")
            defaults.set(rules.chargeLimit, forKey: "chargeLimit")
            defaults.set(rules.deviceLow, forKey: "deviceLowThreshold")
        }
    }

    var voice: Voice { Voice(isSerious: isSerious || !Voice.hasJokes, quip: quip) }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func bool(_ key: String, default value: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? value : defaults.bool(forKey: key)
        }
        // A hand-edited plist may hold anything, and the far ends of Int overflow the sums done with these.
        func int(_ key: String, default value: Int) -> Int {
            min(max(defaults.object(forKey: key) as? Int ?? value, 0), 1_000_000)
        }
        appIcon = defaults.string(forKey: "appIcon").flatMap(AppIconChoice.init) ?? .split
        menuBarStyle = defaults.string(forKey: "menuBarStyle").flatMap(MenuBarStyle.init) ?? .percentage
        popUpPosition = defaults.string(forKey: "popUpPosition").flatMap(PopUpPosition.init) ?? .top
        showsPopUp = bool("showsPopUp", default: true)
        sendsNotifications = bool("sendsNotifications", default: true)
        playsSounds = bool("playsSounds", default: true)
        showsDevices = bool("showsDevices", default: false)
        isSerious = bool("isSerious", default: false)
        quip = int("quip", default: 0)
        let standard = AlertRules()
        rules = AlertRules(low: int("lowThreshold", default: standard.low),
                           chargeLimit: int("chargeLimit", default: standard.chargeLimit),
                           deviceLow: int("deviceLowThreshold", default: standard.deviceLow))
    }
}
