import Foundation
import UserNotifications

/// Local notifications only; nothing leaves the phone.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    func start() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Asks the first time; afterwards returns the user's existing choice.
    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    func send(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        // One identifier, so a newer alert replaces the older one.
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "low-battery", content: content, trigger: nil))
    }

    /// Show the alert even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
