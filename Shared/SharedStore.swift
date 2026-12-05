import Foundation
import WidgetKit

final class SharedStore: ObservableObject {
    static let shared = SharedStore()
    static let appGroupId = "group.com.school.schedule9e"

    private let defaults: UserDefaults
    private let lessonsKey = "school_lessons_v1"
    private let studentsKey = "school_students_v1"
    private let presentIdsKey = "school_present_ids_v1"
    private let settingsKey = "school_notification_settings_v1"

    @Published var lessons: [Lesson] = [] {
        didSet { saveLessons() }
    }

    @Published var students: [Student] = [] {
        didSet { saveStudents() }
    }

    @Published var presentStudentIds: Set<Int> = [] {
        didSet { savePresentIds() }
    }

    @Published var notificationSettings: NotificationSettings = NotificationSettings() {
        didSet { saveSettings() }
    }

    private init() {
        self.defaults = UserDefaults(suiteName: Self.appGroupId) ?? .standard
        loadAll()
    }

    private func loadAll() {
        if let data = defaults.data(forKey: lessonsKey),
           let decoded = try? JSONDecoder().decode([Lesson].self, from: data),
           !decoded.isEmpty {
            self.lessons = decoded
        } else {
            self.lessons = DefaultData.sampleLessons
        }

        if let data = defaults.data(forKey: studentsKey),
           let decoded = try? JSONDecoder().decode([Student].self, from: data),
           !decoded.isEmpty {
            self.students = decoded
        } else {
            self.students = DefaultData.students
        }

        if let array = defaults.array(forKey: presentIdsKey) as? [Int] {
            self.presentStudentIds = Set(array)
        }

        if let data = defaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(NotificationSettings.self, from: data) {
            self.notificationSettings = decoded
        }
    }

    private func saveLessons() {
        if let data = try? JSONEncoder().encode(lessons) {
            defaults.set(data, forKey: lessonsKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func saveStudents() {
        if let data = try? JSONEncoder().encode(students) {
            defaults.set(data, forKey: studentsKey)
        }
    }

    private func savePresentIds() {
        defaults.set(Array(presentStudentIds), forKey: presentIdsKey)
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(notificationSettings) {
            defaults.set(data, forKey: settingsKey)
        }
    }

    /// Returns students who are NOT checked (i.e. absent)
    func absentStudents() -> [Student] {
        students.filter { !presentStudentIds.contains($0.id) }
    }

    func resetStudentsToDefault() {
        students = DefaultData.students
        presentStudentIds = []
    }

    func exportScheduleJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(lessons),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    func importScheduleJSON(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([Lesson].self, from: data) else {
            return false
        }
        lessons = decoded
        return true
    }

    /// Static reader for WidgetKit timeline provider
    static func loadLessonsForWidget() -> [Lesson] {
        let defaults = UserDefaults(suiteName: appGroupId) ?? .standard
        if let data = defaults.data(forKey: "school_lessons_v1"),
           let decoded = try? JSONDecoder().decode([Lesson].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        return DefaultData.sampleLessons
    }
}
