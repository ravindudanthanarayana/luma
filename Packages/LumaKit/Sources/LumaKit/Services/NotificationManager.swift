import Foundation
@preconcurrency import UserNotifications

public protocol Notifying: Sendable {
    func post(title: String, body: String) async
}

/// Posts local notifications. Nothing leaves the Mac.
public struct NotificationManager: Notifying {
    public init() {}

    public func post(title: String, body: String) async {
        // Unit tests run outside an app bundle, where the notification center isn't available.
        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await center.add(request)
    }
}
