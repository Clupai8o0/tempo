import AudioToolbox
import Foundation
import UserNotifications

/// The end of a rest or a hold: a short sound in the app, and a notification when the phone is locked.
/// iOS keeps the notification to itself while Tempo is in front.
enum RestNotice {
    private static let id = "rest"
    /// Off in screenshots and UI tests, so no permission dialog covers the screen.
    nonisolated(unsafe) static var enabled = true

    @MainActor
    static func schedule(at end: Date, title: String, body: String? = nil, on comfort: Comfort) {
        guard enabled, comfort.restNotice, end.timeIntervalSinceNow > 1 else {
            return
        }
        let sound = comfort.restSound
        Task {
            let center = UNUserNotificationCenter.current()
            var status = await center.notificationSettings().authorizationStatus
            if status == .notDetermined {
                status = (try? await center.requestAuthorization(options: [.alert, .sound])) == true ? .authorized : .denied
            }
            let left = end.timeIntervalSinceNow
            guard status == .authorized || status == .provisional, left > 1 else {
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body ?? ""
            content.sound = sound ? .default : nil
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    /// A system sound follows the ring switch and never stops the person's music.
    static func chime(on comfort: Comfort) {
        guard comfort.restSound else {
            return
        }
        AudioServicesPlaySystemSound(1057)
    }
}
