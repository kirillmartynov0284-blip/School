import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject var store: SharedStore
    @EnvironmentObject var notifications: NotificationManager

    @State private var selectedWeekday: Int = {
        let wd = ScheduleHelper.currentWeekday()
        return (1...6).contains(wd) ? wd : 1
    }()
    @State private var showAddLesson = false
    @State private var editingLesson: Lesson?
    @State private var showImportSheet = false
    @State private var importText = ""
    @State private var importError = false
    @State private var now = Date()

    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var dayLessons: [Lesson] {
        ScheduleHelper.lessons(for: selectedWeekday, in: store.lessons)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusBanner
                    .padding(.horizontal)
                    .padding(.top, 8)

                weekdayPicker
                    .padding(.vertical, 10)

                if dayLessons.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .font(.system(size: 44))
                            .foregroundStyle(.secondary)
                        Text("На этот день уроков нет")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Button("Добавить урок") {
                            showAddLesson = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(Array(dayLessons.enumerated()), id: \.element.id) { index, lesson in
                            Button {
                                editingLesson = lesson
                            } label: {
                                LessonRow(lesson: lesson)
                            }
                            .buttonStyle(.plain)

                            if index + 1 < dayLessons.count,
                               let end = lesson.endMinutes,
                               let nextStart = dayLessons[index + 1].startMinutes,
                               nextStart > end {
                                BreakRow(minutes: nextStart - end)
                            }
                        }
                        .onDelete(perform: deleteLessons)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Расписание")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        importText = store.exportScheduleJSON()
                        importError = false
                        showImportSheet = true
                    } label: {
                        Image(systemName: "square.and.arrow.down.on.square")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddLesson = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddLesson) {
                AddLessonSheet(weekday: selectedWeekday, nextNumber: (dayLessons.last?.number ?? 0) + 1) { newLesson in
                    store.lessons.append(newLesson)
                    notifications.rescheduleAll(lessons: store.lessons, settings: store.notificationSettings)
                }
            }
            .sheet(item: $editingLesson) { lesson in
                EditLessonSheet(lesson: lesson) { updated in
                    if let idx = store.lessons.firstIndex(where: { $0.id == updated.id }) {
                        store.lessons[idx] = updated
                        notifications.rescheduleAll(lessons: store.lessons, settings: store.notificationSettings)
                    }
                }
            }
            .sheet(isPresented: $showImportSheet) {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Вставьте JSON расписания или скопируйте текущее для редактирования:")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        TextEditor(text: $importText)
                            .font(.system(.caption, design: .monospaced))
                            .padding(8)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))

                        if importError {
                            Text("Ошибка формата JSON. Проверьте синтаксис.")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                    .padding()
                    .navigationTitle("Импорт / Экспорт")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Закрыть") { showImportSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Сохранить") {
                                if store.importScheduleJSON(importText) {
                                    notifications.rescheduleAll(lessons: store.lessons, settings: store.notificationSettings)
                                    showImportSheet = false
                                } else {
                                    importError = true
                                }
                            }
                        }
                    }
                }
            }
            .onReceive(timer) { date in
                now = date
            }
        }
    }

    @ViewBuilder
    private var statusBanner: some View {
        let status = ScheduleHelper.status(for: now, in: store.lessons)
        HStack(spacing: 12) {
            switch status {
            case .inLesson(let current, let left, _):
                Image(systemName: "book.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Сейчас: \(current.subject)")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Осталось \(left) мин • до \(current.endTime)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                }
            case .inBreak(let left, let next):
                Image(systemName: "cup.and.saucer.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Перемена • \(left) мин")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Далее: \(next.subject) в \(next.startTime)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                }
            case .beforeSchool(let next, let until):
                Image(systemName: "sunrise.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Скоро 1-й урок: \(next.subject)")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Начало в \(next.startTime) (через \(until) мин)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                }
            case .afterSchool:
                Image(systemName: "checkmark.seal.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                Text("Уроки на сегодня закончились")
                    .font(.headline)
                    .foregroundStyle(.white)
            case .noLessons:
                Image(systemName: "moon.stars.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                Text("Сегодня выходной")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            Spacer()
        }
        .padding()
        .background(bannerColor(for: status).gradient)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func bannerColor(for status: ScheduleStatus) -> Color {
        switch status {
        case .inLesson: return .blue
        case .inBreak: return .orange
        case .beforeSchool: return .indigo
        case .afterSchool, .noLessons: return .green
        }
    }

    private var weekdayPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(1...6, id: \.self) { day in
                    let isSelected = selectedWeekday == day
                    Button {
                        selectedWeekday = day
                    } label: {
                        Text(ScheduleHelper.shortWeekdayNames[day] ?? "")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 48, height: 36)
                            .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal)
        }
    }

    private func deleteLessons(at offsets: IndexSet) {
        let idsToDelete = offsets.map { dayLessons[$0].id }
        store.lessons.removeAll { idsToDelete.contains($0.id) }
        notifications.rescheduleAll(lessons: store.lessons, settings: store.notificationSettings)
    }
}

private struct LessonRow: View {
    let lesson: Lesson

    var body: some View {
        HStack(spacing: 12) {
            Text("\(lesson.number)")
                .font(.headline)
                .frame(width: 30, height: 30)
                .background(Color.accentColor.opacity(0.15))
                .foregroundStyle(Color.accentColor)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(lesson.subject)
                    .font(.body.weight(.medium))
                if !lesson.room.isEmpty {
                    Text("Кабинет \(lesson.room)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(lesson.startTime)
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                Text(lesson.endTime)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct BreakRow: View {
    let minutes: Int

    var body: some View {
        HStack {
            Image(systemName: "cup.and.saucer")
                .font(.caption)
                .foregroundStyle(.orange)
            Text("Перемена \(minutes) мин")
                .font(.caption.weight(.medium))
                .foregroundStyle(.orange)
            Spacer()
        }
        .listRowBackground(Color.orange.opacity(0.08))
    }
}

private struct AddLessonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let weekday: Int
    @State var number: Int
    @State var subject = ""
    @State var room = ""
    @State var startTime = "08:30"
    @State var endTime = "09:15"
    let onSave: (Lesson) -> Void

    init(weekday: Int, nextNumber: Int, onSave: @escaping (Lesson) -> Void) {
        self.weekday = weekday
        self._number = State(initialValue: nextNumber)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Урок № \(number)", value: $number, in: 1...12)
                TextField("Предмет", text: $subject)
                TextField("Кабинет (необязательно)", text: $room)
                TextField("Начало (ЧЧ:ММ)", text: $startTime)
                    .keyboardType(.numbersAndPunctuation)
                TextField("Конец (ЧЧ:ММ)", text: $endTime)
                    .keyboardType(.numbersAndPunctuation)
            }
            .navigationTitle("Новый урок")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить") {
                        let lesson = Lesson(
                            weekday: weekday,
                            number: number,
                            subject: subject.trimmingCharacters(in: .whitespacesAndNewlines),
                            room: room.trimmingCharacters(in: .whitespacesAndNewlines),
                            startTime: startTime,
                            endTime: endTime
                        )
                        onSave(lesson)
                        dismiss()
                    }
                    .disabled(subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct EditLessonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let original: Lesson
    @State private var number: Int
    @State private var subject: String
    @State private var room: String
    @State private var startTime: String
    @State private var endTime: String
    let onSave: (Lesson) -> Void

    init(lesson: Lesson, onSave: @escaping (Lesson) -> Void) {
        self.original = lesson
        self._number = State(initialValue: lesson.number)
        self._subject = State(initialValue: lesson.subject)
        self._room = State(initialValue: lesson.room)
        self._startTime = State(initialValue: lesson.startTime)
        self._endTime = State(initialValue: lesson.endTime)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Урок № \(number)", value: $number, in: 1...12)
                TextField("Предмет", text: $subject)
                TextField("Кабинет (необязательно)", text: $room)
                TextField("Начало (ЧЧ:ММ)", text: $startTime)
                    .keyboardType(.numbersAndPunctuation)
                TextField("Конец (ЧЧ:ММ)", text: $endTime)
                    .keyboardType(.numbersAndPunctuation)
            }
            .navigationTitle("Изменить урок")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        var updated = original
                        updated.number = number
                        updated.subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.room = room.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.startTime = startTime
                        updated.endTime = endTime
                        onSave(updated)
                        dismiss()
                    }
                    .disabled(subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
