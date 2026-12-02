import Foundation
import UserNotifications

/// Local user notifications for the "you're not tracking" reminder.
@MainActor
public enum Notifier {
    /// Ask for permission to show notifications. Idempotent — the system only
    /// prompts the first time. Call when the user opts in.
    /// `onGranted` runs once permission is granted, so a notification posted
    /// from it isn't dropped while the first prompt is still open.
    public static func requestAuthorization(onGranted: (@Sendable () -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            if granted { onGranted?() }
        }
    }

    /// Fire the "not tracking" reminder immediately.
    public static func notifyNotTracking() {
        let content = UNMutableNotificationContent()
        content.title = "Conan"
        content.body = "You've been working without a timer running. Start tracking?"
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "conan.not-tracking-reminder",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    /// Confirms a stop-all from the global shortcut, which has no preview.
    public static func notifyStopped(_ summary: String) {
        let content = UNMutableNotificationContent()
        content.title = "Stopped \(summary)"
        content.body = "Time is saved. Resume all from the menu bar to continue."
        let request = UNNotificationRequest(identifier: "conan.stopped-all", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    /// Confirms a resume from the global shortcut, which has no preview.
    public static func notifyResumed(_ summary: String) {
        let content = UNMutableNotificationContent()
        content.title = "Resumed \(summary)"
        // Same identifier as the stop notification, so this one replaces it.
        let request = UNNotificationRequest(identifier: "conan.stopped-all", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
