import SwiftData
import SwiftUI

@main
struct DocrApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(StorageKey.appearance) private var appearance: AppearanceSetting = .system

    @StateObject private var router = Router()
    @StateObject private var lock = AppLock()
    private let container = Persistence.makeContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(router)
                .environmentObject(lock)
                .preferredColorScheme(appearance.colorScheme)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }
}
