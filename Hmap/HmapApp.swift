import SwiftUI
import UserNotifications

@main
struct HmapApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var tester = NotificationTester()
    @StateObject private var keeper = BackgroundKeeper()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tester)
                .environmentObject(keeper)
        }
    }
}

/// Cho thông báo hiện cả khi app đang mở (phép thử "app đang mở").
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
