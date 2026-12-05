import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ScheduleView()
                .tabItem {
                    Label("Расписание", systemImage: "calendar.badge.clock")
                }

            AttendanceView()
                .tabItem {
                    Label("Отсутствующие", systemImage: "person.2.badge.gearshape")
                }

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "bell.badge")
                }
        }
    }
}
