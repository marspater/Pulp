import UserNotifications

enum Notifier {
    /// Next to the pop-up, a notification goes quietly to Notification Center, which macOS allows without asking.
    /// As the only channel it has to be a banner, and for that macOS asks for permission.
    static func send(_ event: PowerEvent, snapshot: BatterySnapshot?, voice: Voice, asBanner: Bool) async {
        let center = UNUserNotificationCenter.current()
        // False or an error means the user said no. Then there is simply no notification. No means no.
        guard (try? await center.requestAuthorization(options: asBanner ? [.alert] : [.alert, .provisional])) == true
        else { return }
        let content = UNMutableNotificationContent()
        content.title = voice.title(event, snapshot)
        content.body = String(voice.message(event, snapshot).characters)
        // The pop-up shows the level next to the words. Here, the words are all there is.
        if let level = event.level?.percent, !(content.title + content.body).contains(level) { content.title += " (\(level))" }
        content.interruptionLevel = asBanner ? .active : .passive
        // One identifier per kind, so a newer warning replaces the old one.
        try? await center.add(UNNotificationRequest(identifier: event.identifier, content: content, trigger: nil))
    }
}
