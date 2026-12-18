import SwiftUI

/// Gốc giao diện: áp dụng chế độ Hệ thống/Tối theo cài đặt.
struct RootView: View {
    @AppStorage(SettingsKey.forceDark) private var forceDark = false

    var body: some View {
        NavView()
            .preferredColorScheme(forceDark ? ColorScheme.dark : nil)
    }
}
