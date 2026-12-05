import SwiftUI

struct AttendanceView: View {
    @EnvironmentObject var store: SharedStore
    @State private var searchText = ""
    @State private var showAbsentResult = false
    @State private var copiedToast = false

    private var filteredStudents: [Student] {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return store.students
        }
        let query = searchText.lowercased()
        return store.students.filter { $0.fullName.lowercased().contains(query) }
    }

    private var absentStudents: [Student] {
        store.absentStudents()
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    Section {
                        ForEach(filteredStudents) { student in
                            let isPresent = store.presentStudentIds.contains(student.id)
                            Button {
                                if isPresent {
                                    store.presentStudentIds.remove(student.id)
                                } else {
                                    store.presentStudentIds.insert(student.id)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: isPresent ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(isPresent ? .green : .secondary)

                                    Text(student.fullName)
                                        .foregroundStyle(.primary)

                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Отметьте присутствующих (\(store.presentStudentIds.count) из \(store.students.count))")
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, prompt: "Поиск ученика")

                // Sticky bottom button
                VStack(spacing: 8) {
                    Button {
                        showAbsentResult = true
                    } label: {
                        HStack {
                            Image(systemName: "person.fill.xmark")
                            Text("Отметить отсутствующих")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("Посещаемость")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Выбрать всех") {
                            store.presentStudentIds = Set(store.students.map(\.id))
                        }
                        Button("Снять всех") {
                            store.presentStudentIds.removeAll()
                        }
                    } label: {
                        Image(systemName: "checklist")
                    }
                }
            }
            .sheet(isPresented: $showAbsentResult) {
                AbsentResultSheet(absent: absentStudents, copiedToast: $copiedToast)
            }
        }
    }
}

private struct AbsentResultSheet: View {
    @Environment(\.dismiss) private var dismiss
    let absent: [Student]
    @Binding var copiedToast: Bool

    private var summaryText: String {
        if absent.isEmpty {
            return "Сегодня все присутствуют!"
        }
        let names = absent.map(\.fullName).joined(separator: ", ")
        return "Сегодня отсутствуют (\(absent.count)): \(names)"
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if absent.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(.green)
                        Text("Сегодня все присутствуют!")
                            .font(.title3.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text("Сегодня отсутствуют (\(absent.count)):")
                        .font(.headline)

                    List(absent) { student in
                        HStack {
                            Image(systemName: "person.slash")
                                .foregroundStyle(.red)
                            Text(student.fullName)
                        }
                    }
                    .listStyle(.insetGrouped)

                    Button {
                        UIPasteboard.general.string = summaryText
                        copiedToast = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedToast = false
                        }
                    } label: {
                        HStack {
                            Image(systemName: copiedToast ? "checkmark" : "doc.on.doc")
                            Text(copiedToast ? "Скопировано!" : "Скопировать список")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(copiedToast ? Color.green : Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top)
            .navigationTitle("Отсутствующие")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
