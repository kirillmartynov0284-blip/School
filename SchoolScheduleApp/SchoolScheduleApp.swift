import SwiftUI

@main
struct SchoolScheduleApp: App {
    @StateObject private var store = SharedStore.shared
    @StateObject private var notifications = NotificationManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(notifications)
                .onAppear {
                    notifications.requestPermission { granted in
                        if granted {
                            notifications.rescheduleAll(
                                lessons: store.lessons,
                                settings: store.notificationSettings
                            )
                        }
                    }
                }
        }
    }
}
