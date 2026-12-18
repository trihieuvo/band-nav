import SwiftUI

/// Màn Cài đặt (sheet). Mặc định @AppStorage khớp đúng AppSettings.registerDefaults().
struct ContentView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester
    @EnvironmentObject private var places: PlaceStore

    @AppStorage(SettingsKey.avoidHighways) private var avoidHighways = true
    @AppStorage(SettingsKey.avoidTolls) private var avoidTolls = false
    @AppStorage(SettingsKey.bandEnabled) private var bandEnabled = true
    @AppStorage(SettingsKey.speedBasedMilestones) private var speedBasedMilestones = true
    @AppStorage(SettingsKey.muteNotificationSound) private var muteNotificationSound = false
    @AppStorage(SettingsKey.cleanupNotifications) private var cleanupNotifications = true
    @AppStorage(SettingsKey.keepScreenOn) private var keepScreenOn = true
    @AppStorage(SettingsKey.forceDark) private var forceDark = false
    @AppStorage(SettingsKey.voiceEnabled) private var voiceEnabled = false

    @State private var showClearRecentsConfirm = false

    var body: some View {
        NavigationStack {
            List {
                routingSection
                notificationSection
                screenSection
                placesSection
                toolsSection
                aboutSection
            }
            .navigationTitle("Cài đặt")
            .preferredColorScheme(forceDark ? ColorScheme.dark : nil)
            .alert("Xoá điểm gần đây?", isPresented: $showClearRecentsConfirm) {
                Button("Xoá", role: .destructive) {
                    places.clearRecents()
                }
                Button("Huỷ", role: .cancel) { }
            } message: {
                Text("Danh sách 5 điểm gần đây sẽ bị xoá. Nhà và Cơ quan vẫn được giữ.")
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Button("Xong") {
                        dismiss()
                    }
                    .buttonStyle(PrimaryBigButtonStyle())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial)
            }
            .onAppear {
                nav.refreshResumableTrip()
                tester.refreshAuthorization()
            }
        }
    }

    private var routingSection: some View {
        Section {
            settingsToggle("Tránh cao tốc", isOn: $avoidHighways)
            settingsToggle("Tránh đường thu phí", isOn: $avoidTolls)
            settingsToggle("Mốc báo theo tốc độ", isOn: $speedBasedMilestones)
        } header: {
            Text("Dẫn đường")
        } footer: {
            Text("Xe máy luôn tránh cao tốc. Mốc báo theo tốc độ dùng thời gian tới chỗ rẽ, tối đa 3 mốc mỗi ngã rẽ.")
        }
    }

    private var notificationSection: some View {
        Section {
            settingsToggle("Gửi thông báo sang band", isOn: $bandEnabled)
            settingsToggle("Tắt âm thông báo", isOn: $muteNotificationSound)
            settingsToggle("Tự dọn thông báo cũ", isOn: $cleanupNotifications)
            settingsToggle("Đọc hướng dẫn bằng giọng nói", isOn: $voiceEnabled)
        } header: {
            Text("Thông báo & giọng nói")
        } footer: {
            Text("Giọng đọc tiếng Việt mặc định tắt; bật khi bạn muốn nghe hướng dẫn.")
        }
    }

    private var screenSection: some View {
        Section {
            settingsToggle("Giữ màn hình sáng khi dẫn đường", isOn: $keepScreenOn)
            settingsToggle("Giao diện tối", isOn: $forceDark)
        } header: {
            Text("Màn hình")
        } footer: {
            Text("Tắt giao diện tối để dùng theo cài đặt Hệ thống của iOS.")
        }
    }

    private var placesSection: some View {
        Section {
            Text(placesSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
            if !places.recents.isEmpty {
                Button(role: .destructive) {
                    showClearRecentsConfirm = true
                } label: {
                    Label("Xoá điểm gần đây", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }
            if nav.resumableTrip != nil {
                Button(role: .destructive) {
                    nav.discardResumableTrip()
                } label: {
                    Label("Xoá chuyến đang lưu", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }
        } header: {
            Text("Địa điểm")
        }
    }

    private var toolsSection: some View {
        Section {
            NavigationLink {
                DiagnosticsView()
            } label: {
                Label("Chẩn đoán quyền & thiết bị", systemImage: "stethoscope")
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            }
            NavigationLink {
                AdvancedView()
            } label: {
                Label("Nâng cao", systemImage: "slider.horizontal.3")
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            }
        } header: {
            Text("Kiểm tra")
        } footer: {
            Text("Nâng cao gồm mô phỏng, nhật ký và phòng thử Band 9.")
        }
    }

    private var aboutSection: some View {
        Section("Giới thiệu") {
            Text("Hmap dẫn đường xe máy và gửi chỉ dẫn sang Huawei Band 9 qua thông báo cục bộ.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var placesSummary: String {
        let home = places.home?.name ?? "chưa đặt"
        let work = places.work?.name ?? "chưa đặt"
        return "Nhà: \(home) · Cơ quan: \(work) · Gần đây: \(places.recents.count)/5"
    }

    private func settingsToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .frame(minHeight: 52)
    }
}
