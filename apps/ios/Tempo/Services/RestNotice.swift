import AudioToolbox
import Foundation
import UserNotifications

/// The end of a rest or a hold: a short sound in the app, and a notification when the phone is locked.
/// iOS keeps the notification to itself while Tempo is in front.
@MainActor
enum RestNotice {
    /// Counts up with every schedule and cancel, so one that was still waiting for iOS knows it is out of date.
    private static var latest = 0
    /// Off in screenshots and UI tests, so no permission dialog covers the screen.
    static var enabled = true

    static func schedule(at end: Date, title: String, body: String? = nil, on comfort: Comfort) {
        cancel()
        guard enabled, comfort.restNotice, end.timeIntervalSinceNow > 1 else {
            return
        }
        let sound = comfort.restSound
        let mine = latest
        Task {
            let center = UNUserNotificationCenter.current()
            var status = await center.notificationSettings().authorizationStatus
            if status == .notDetermined {
                status = (try? await center.requestAuthorization(options: [.alert, .sound])) == true ? .authorized : .denied
            }
            let left = end.timeIntervalSinceNow
            guard status == .authorized || status == .provisional, left > 1, mine == latest else {
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body ?? ""
            content.sound = sound ? .default : nil
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)
            let id = "rest-\(mine)"
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            if mine != latest {
                center.removePendingNotificationRequests(withIdentifiers: [id])
            }
        }
    }

    /// Tempo sends no other notifications, so clearing them all also catches one left by an earlier launch.
    static func cancel() {
        latest += 1
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// A system sound follows the ring switch and never stops the person's music.
    static func chime(on comfort: Comfort) {
        guard comfort.restSound else {
            return
        }
        AudioServicesPlaySystemSound(1057)
    }
}
