import Foundation
import UserNotifications

final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    @Published var isAuthorized = false

    private init() {
        checkAuthorization()
    }

    func checkAuthorization() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }

    func requestPermission(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                self.isAuthorized = granted
                completion?(granted)
            }
        }
    }

    /// Schedules local weekly notifications for all lessons, breaks, and daily attendance reminders.
    func rescheduleAll(lessons: [Lesson], settings: NotificationSettings) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        for weekday in 1...6 {
            let dayLessons = ScheduleHelper.lessons(for: weekday, in: lessons)
            guard !dayLessons.isEmpty else { continue }

            // Foundation Calendar weekday: 1 = Sun, 2 = Mon ... 7 = Sat
            let calWeekday = weekday + 1

            // 1. Daily attendance reminder before the first lesson
            if settings.notifyAttendanceReminder,
               let first = dayLessons.first,
               let startMin = first.startMinutes {
                let reminderMin = max(0, startMin - settings.attendanceReminderMinutesBefore)
                scheduleWeeklyNotification(
                    id: "attendance_\(weekday)",
                    title: "Отметь отсутствующих",
                    body: "Скоро начнётся 1-й урок (\(first.subject) в \(first.startTime)). Не забудь отметить отсутствующих!",
                    calWeekday: calWeekday,
                    hour: reminderMin / 60,
                    minute: reminderMin % 60
                )
            }

            for (index, lesson) in dayLessons.enumerated() {
                // 2. Lesson start notification
                if settings.notifyLessonStart, let startMin = lesson.startMinutes {
                    let roomText = lesson.room.isEmpty ? "" : " (каб. \(lesson.room))"
                    scheduleWeeklyNotification(
                        id: "lesson_\(weekday)_\(lesson.number)",
                        title: "Урок \(lesson.number): \(lesson.subject)",
                        body: "Начинается в \(lesson.startTime)\(roomText)",
                        calWeekday: calWeekday,
                        hour: startMin / 60,
                        minute: startMin % 60
                    )
                }

                // 3. Break start notification (when current lesson ends and there's a next lesson)
                if settings.notifyBreakStart,
                   index + 1 < dayLessons.count,
                   let endMin = lesson.endMinutes {
                    let next = dayLessons[index + 1]
                    let breakLen = (next.startMinutes ?? endMin) - endMin
                    let breakText = breakLen > 0 ? "Перемена \(breakLen) мин" : "Перемена"
                    scheduleWeeklyNotification(
                        id: "break_\(weekday)_\(lesson.number)",
                        title: breakText,
                        body: "Следующий урок: \(next.subject) в \(next.startTime)",
                        calWeekday: calWeekday,
                        hour: endMin / 60,
                        minute: endMin % 60
                    )
                }
            }
        }
    }

    private func scheduleWeeklyNotification(
        id: String,
        title: String,
        body: String,
        calWeekday: Int,
        hour: Int,
        minute: Int
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.weekday = calWeekday
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
