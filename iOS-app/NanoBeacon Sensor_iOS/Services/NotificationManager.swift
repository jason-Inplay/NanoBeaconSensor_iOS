import Foundation
import UserNotifications

final class NotificationManager: ObservableObject {
    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private var lastNotificationAt: [String: Date] = [:]

    init() {
        refreshAuthorizationStatus()
    }

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            self?.refreshAuthorizationStatus()
        }
    }

    func refreshAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.authorizationStatus = settings.authorizationStatus
            }
        }
    }

    func scheduleThresholdNotification(deviceName: String, deviceId: String, direction: ThresholdDirection, temperatureC: Double, cooldownSeconds: Int) {
        let now = Date()
        let key = "\(deviceId)-\(direction.rawValue)"
        if let last = lastNotificationAt[key], now.timeIntervalSince(last) < TimeInterval(cooldownSeconds) {
            return
        }
        lastNotificationAt[key] = now

        let content = UNMutableNotificationContent()
        content.title = "Temperature Alert"
        content.body = "\(deviceName): \(String(format: "%.2f", temperatureC)) °C (\(direction.rawValue))"
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
