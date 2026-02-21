import UserNotifications

enum NotificationService {
    static func requestAccess() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            print("Notification permission error: \(error)")
            return false
        }
    }

    static func scheduleTimer(minutes: Int, label: String) async -> String {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        guard settings.authorizationStatus == .authorized else {
            return "Notification permission not granted. Please enable in Settings."
        }

        let content = UNMutableNotificationContent()
        content.title = "Timer"
        content.body = label
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(minutes * 60),
            repeats: false
        )

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            return "Timer set for \(minutes) minute\(minutes == 1 ? "" : "s"): \(label)"
        } catch {
            return "Failed to set timer: \(error.localizedDescription)"
        }
    }
}
