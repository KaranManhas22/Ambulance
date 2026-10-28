import Foundation
import UserNotifications

/// Presents the real-time booking activity received over Socket.IO as an iOS notification.
final class ActivityNotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ActivityNotificationService()

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermissionIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .badge, .sound]) { _, error in
                if let error {
                    print("Notification permission error: \(error.localizedDescription)")
                }
            }
        }
    }

    func notify(title: String, body: String, bookingID: String, activity: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["bookingId": bookingID, "activity": activity]

        // A unique identifier preserves each trip milestone in Notification Center.
        let identifier = "booking.\(bookingID).\(activity).\(UUID().uuidString)"
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        ) { error in
            if let error {
                print("Unable to show activity notification: \(error.localizedDescription)")
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
