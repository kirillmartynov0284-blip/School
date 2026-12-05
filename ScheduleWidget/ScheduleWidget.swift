import WidgetKit
import SwiftUI

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let status: ScheduleStatus
    let todayLessons: [Lesson]
}

struct ScheduleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(
            date: Date(),
            status: .inLesson(
                current: Lesson(weekday: 1, number: 1, subject: "Алгебра", room: "204", startTime: "08:30", endTime: "09:15"),
                minutesLeft: 25,
                nextLesson: Lesson(weekday: 1, number: 2, subject: "Русский язык", room: "301", startTime: "09:25", endTime: "10:10")
            ),
            todayLessons: []
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        let now = Date()
        let lessons = SharedStore.loadLessonsForWidget()
        let weekday = ScheduleHelper.currentWeekday(for: now)
        let entry = ScheduleEntry(
            date: now,
            status: ScheduleHelper.status(for: now, in: lessons),
            todayLessons: ScheduleHelper.lessons(for: weekday, in: lessons)
        )
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let now = Date()
        let lessons = SharedStore.loadLessonsForWidget()
        let weekday = ScheduleHelper.currentWeekday(for: now)
        let todayLessons = ScheduleHelper.lessons(for: weekday, in: lessons)

        var entries: [ScheduleEntry] = []
        entries.append(ScheduleEntry(
            date: now,
            status: ScheduleHelper.status(for: now, in: lessons),
            todayLessons: todayLessons
        ))

        let cal = Calendar.current
        let startOfDay = cal.startOfDay(for: now)
        var refreshDates: [Date] = []

        for lesson in todayLessons {
            if let s = lesson.startMinutes, let d = cal.date(byAdding: .minute, value: s, to: startOfDay), d > now {
                refreshDates.append(d)
            }
            if let e = lesson.endMinutes, let d = cal.date(byAdding: .minute, value: e, to: startOfDay), d > now {
                refreshDates.append(d)
            }
        }

        for date in refreshDates.sorted() {
            entries.append(ScheduleEntry(
                date: date,
                status: ScheduleHelper.status(for: date, in: lessons),
                todayLessons: todayLessons
            ))
        }

        let nextMidnight = cal.date(byAdding: .day, value: 1, to: startOfDay) ?? now.addingTimeInterval(3600)
        let timeline = Timeline(entries: entries, policy: .after(nextMidnight))
        completion(timeline)
    }
}

struct ScheduleWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: ScheduleEntry

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        case .accessoryRectangular:
            accessoryView
        default:
            smallView
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "clock.fill")
                    .foregroundStyle(.blue)
                Text("Уроки")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Spacer()

            switch entry.status {
            case .inLesson(let current, let left, let next):
                Text(current.subject)
                    .font(.headline)
                    .lineLimit(2)
                Text("До \(current.endTime) (\(left) мин)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let next {
                    Text("Далее: \(next.subject)")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                        .lineLimit(1)
                }
            case .inBreak(let left, let next):
                Text("Перемена \(left) мин")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text("Далее: \(next.subject)")
                    .font(.caption)
                    .lineLimit(2)
                Text("в \(next.startTime)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            case .beforeSchool(let next, _):
                Text("1-й урок")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(next.subject)
                    .font(.headline)
                    .lineLimit(2)
                Text("в \(next.startTime)")
                    .font(.caption)
                    .foregroundStyle(.blue)
            case .afterSchool:
                Text("Уроки закончились")
                    .font(.headline)
                    .foregroundStyle(.green)
            case .noLessons:
                Text("Выходной")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var mediumView: some View {
        HStack(spacing: 16) {
            smallView
                .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Сегодня")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                if entry.todayLessons.isEmpty {
                    Text("Нет уроков")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.todayLessons.prefix(4)) { lesson in
                        HStack(spacing: 6) {
                            Text(lesson.startTime)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text(lesson.subject)
                                .font(.caption)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical)
            .padding(.trailing)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var accessoryView: some View {
        VStack(alignment: .leading, spacing: 2) {
            switch entry.status {
            case .inLesson(let current, _, _):
                Text("\(current.subject)")
                    .font(.headline)
                Text("До \(current.endTime)")
                    .font(.caption)
            case .inBreak(let left, let next):
                Text("Перемена \(left)м")
                    .font(.headline)
                Text("Далее: \(next.subject)")
                    .font(.caption)
            case .beforeSchool(let next, _):
                Text("1-й: \(next.subject)")
                    .font(.headline)
                Text("в \(next.startTime)")
                    .font(.caption)
            case .afterSchool:
                Text("Уроки всё")
                    .font(.headline)
            case .noLessons:
                Text("Выходной")
                    .font(.headline)
            }
        }
        .containerBackground(.clear, for: .widget)
    }
}

@main
struct ScheduleWidget: Widget {
    let kind: String = "ScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleProvider()) { entry in
            ScheduleWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Школьное расписание")
        .description("Показывает текущий урок, перемену и следующий урок.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
