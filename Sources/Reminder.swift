import UserNotifications

/// תזכורת יומית שבה ההלכה עצמה כתובה בהתראה (אייפון מרשה עד 64 ממתינות)
enum Reminder {
    static func schedule(_ halachot: [Halacha], minutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        center.removeAllPendingNotificationRequests()
        guard !halachot.isEmpty else { return true }
        let calendar = Calendar.current
        for offset in 0..<60 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: .now),
                  let when = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: date),
                  when > .now else { continue }
            let h = halachot[Store.day(when) % halachot.count]
            let content = UNMutableNotificationContent()
            content.title = h.t
            content.body = h.h
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: when), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "hy-\(Store.day(when))", content: content, trigger: trigger))
        }
        return true
    }

    static func cancel() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
}
