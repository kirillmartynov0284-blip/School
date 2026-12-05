import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: SharedStore
    @EnvironmentObject var notifications: NotificationManager
    @State private var showSavedAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Локальные уведомления") {
                    Toggle("Напоминание «Отметь отсутствующих»", isOn: $store.notificationSettings.notifyAttendanceReminder)
                    if store.notificationSettings.notifyAttendanceReminder {
                        Stepper(
                            "За \(store.notificationSettings.attendanceReminderMinutesBefore) мин до 1-го урока",
                            value: $store.notificationSettings.attendanceReminderMinutesBefore,
                            in: 5...60,
                            step: 5
                        )
                    }
                    Toggle("Начало каждого урока", isOn: $store.notificationSettings.notifyLessonStart)
                    Toggle("Начало перемены", isOn: $store.notificationSettings.notifyBreakStart)

                    Button("Обновить уведомления") {
                        notifications.requestPermission { granted in
                            if granted {
                                notifications.rescheduleAll(
                                    lessons: store.lessons,
                                    settings: store.notificationSettings
                                )
                                showSavedAlert = true
                            }
                        }
                    }
                }

                Section("Список учеников (9Е)") {
                    Text("Всего учеников: \(store.students.count)")
                        .foregroundStyle(.secondary)
                    Button("Сбросить список к исходному (36 чел.)", role: .destructive) {
                        store.resetStudentsToDefault()
                    }
                }
            }
            .navigationTitle("Настройки")
            .alert("Уведомления обновлены", isPresented: $showSavedAlert) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text("Локальные push-уведомления запланированы по текущему расписанию.")
            }
        }
    }
}
