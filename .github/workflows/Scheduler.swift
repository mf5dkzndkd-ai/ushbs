import Foundation
import UserNotifications

enum Scheduler {
    static let key = "alarms"

    static func store(_ list: [[String: Any]]) {
        UserDefaults.standard.set(list, forKey: key)
    }

    static func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let list = UserDefaults.standard.array(forKey: key) as? [[String: Any]] ?? []
        let cal = Calendar.current
        let now = Date()
        var items: [(Date, [String: Any])] = []

        for a in list {
            guard let on = a["on"] as? Bool, on, let t = a["time"] as? String else { continue }
            let parts = t.split(separator: ":").compactMap { Int($0) }
            if parts.count != 2 { continue }
            let days = a["days"] as? [Int] ?? []
            for k in 0..<8 {
                guard let day = cal.date(byAdding: .day, value: k, to: now),
                      let d = cal.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day),
                      d > now else { continue }
                let wd = cal.component(.weekday, from: d) - 1
                if days.isEmpty || days.contains(wd) {
                    items.append((d, a))
                    if days.isEmpty { break }
                }
            }
        }
        items.sort { $0.0 < $1.0 }

        var budget = 60
        for (d, a) in items {
            let id = a["id"] as? String ?? "x"
            let isBed = (a["bed"] as? Bool) ?? false
            var label = a["label"] as? String ?? ""
            if label.isEmpty { label = "Time to wake up!" }
            for n in 0..<(isBed ? 1 : 6) {
                if budget <= 0 { return }
                budget -= 1
                let fire = d.addingTimeInterval(Double(n) * 60)
                let content = UNMutableNotificationContent()
                content.title = isBed ? "Bedtime" : (n == 0 ? "Wake up!" : "Still asleep?")
                content.body = isBed ? label : label + " Tap to turn off."
                content.sound = isBed ? UNNotificationSound.default : UNNotificationSound(named: UNNotificationSoundName("alarm.wav"))
                content.userInfo = ["alarmId": id]
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let req = UNNotificationRequest(identifier: "\(id)-\(Int(d.timeIntervalSince1970))-\(n)", content: content, trigger: trigger)
                center.add(req, withCompletionHandler: nil)
            }
        }
    }

    static func dismiss(_ id: String) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            var ids: [String] = []
            for r in reqs where (r.content.userInfo["alarmId"] as? String) == id {
                if let t = r.trigger as? UNCalendarNotificationTrigger,
                   let next = t.nextTriggerDate(),
                   next.timeIntervalSinceNow < 600 {
                    ids.append(r.identifier)
                }
            }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
        center.removeAllDeliveredNotifications()
    }
}
