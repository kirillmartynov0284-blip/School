import Foundation

struct Student: Identifiable, Codable, Hashable {
    var id: Int
    var lastName: String
    var firstName: String

    var fullName: String {
        "\(lastName) \(firstName)"
    }
}

struct Lesson: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var weekday: Int // 1 = Пн, 2 = Вт, 3 = Ср, 4 = Чт, 5 = Пт, 6 = Сб
    var number: Int
    var subject: String
    var room: String
    var startTime: String // "HH:mm"
    var endTime: String   // "HH:mm"

    var startMinutes: Int? {
        Self.parseMinutes(startTime)
    }

    var endMinutes: Int? {
        Self.parseMinutes(endTime)
    }

    static func parseMinutes(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, parts[0] >= 0, parts[0] < 24, parts[1] >= 0, parts[1] < 60 else {
            return nil
        }
        return parts[0] * 60 + parts[1]
    }
}

struct NotificationSettings: Codable {
    var notifyAttendanceReminder: Bool = true
    var attendanceReminderMinutesBefore: Int = 10
    var notifyLessonStart: Bool = true
    var notifyBreakStart: Bool = true
}

enum ScheduleStatus {
    case beforeSchool(nextLesson: Lesson, minutesUntil: Int)
    case inLesson(current: Lesson, minutesLeft: Int, nextLesson: Lesson?)
    case inBreak(minutesLeft: Int, nextLesson: Lesson)
    case afterSchool
    case noLessons
}

struct ScheduleHelper {
    static let weekdayNames: [Int: String] = [
        1: "Понедельник",
        2: "Вторник",
        3: "Среда",
        4: "Четверг",
        5: "Пятница",
        6: "Суббота"
    ]

    static let shortWeekdayNames: [Int: String] = [
        1: "Пн", 2: "Вт", 3: "Ср", 4: "Чт", 5: "Пт", 6: "Сб"
    ]

    /// Converts Foundation Calendar weekday (1=Sun, 2=Mon...7=Sat) to our 1=Mon...6=Sat (7=Sun)
    static func currentWeekday(for date: Date = Date()) -> Int {
        let calWeekday = Calendar.current.component(.weekday, from: date)
        return calWeekday == 1 ? 7 : calWeekday - 1
    }

    static func lessons(for weekday: Int, in allLessons: [Lesson]) -> [Lesson] {
        allLessons
            .filter { $0.weekday == weekday }
            .sorted { ($0.startMinutes ?? 0) < ($1.startMinutes ?? 0) }
    }

    static func status(for date: Date = Date(), in allLessons: [Lesson]) -> ScheduleStatus {
        let weekday = currentWeekday(for: date)
        let dayLessons = lessons(for: weekday, in: allLessons)
        guard !dayLessons.isEmpty else { return .noLessons }

        let cal = Calendar.current
        let nowMinutes = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)

        for (index, lesson) in dayLessons.enumerated() {
            guard let start = lesson.startMinutes, let end = lesson.endMinutes else { continue }

            if nowMinutes < start {
                if index == 0 {
                    return .beforeSchool(nextLesson: lesson, minutesUntil: start - nowMinutes)
                } else {
                    return .inBreak(minutesLeft: start - nowMinutes, nextLesson: lesson)
                }
            }

            if nowMinutes >= start && nowMinutes < end {
                let next = index + 1 < dayLessons.count ? dayLessons[index + 1] : nil
                return .inLesson(current: lesson, minutesLeft: end - nowMinutes, nextLesson: next)
            }
        }

        return .afterSchool
    }
}
