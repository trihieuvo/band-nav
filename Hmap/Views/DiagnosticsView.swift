import SwiftUI
import CoreLocation

/// Chẩn đoán quyền vị trí, vị trí chính xác, thông báo + checklist LiveContainer / Huawei Health.
struct DiagnosticsView: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester
    @StateObject private var location = LocationPermissionModel()

    var body: some View {
        List {
            Section("Vị trí") {
                statusRow(title: "Quyền vị trí", value: locationText, ok: locationAuthorized)
                statusRow(
                    title: "Vị trí chính xác",
                    value: location.precise ? "Đang bật" : "Đang tắt (chỉ gần đúng)",
                    ok: location.precise
                )
                statusRow(title: "Độ chính xác GPS", value: accuracyText, ok: accuracyOK)
                if !locationAuthorized {
                    Button {
                        if location.status == .denied || location.status == .restricted {
                            AppSystemSettings.open()
                        } else {
                            location.request()
                        }
                    } label: {
                        Label(
                            location.status == .denied || location.status == .restricted
                                ? "Mở Cài đặt vị trí"
                                : "Xin quyền vị trí",
                            systemImage: "location.fill"
                        )
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    }
                }
                Button {
                    AppSystemSettings.open()
                } label: {
                    Label("Mở Cài đặt iOS", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }

            Section("Thông báo") {
                statusRow(title: "Quyền thông báo", value: notificationText, ok: tester.authorized)
                if let message = tester.errorMessage {
                    Text(message)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !tester.authorized {
                    Button {
                        if tester.permissionDenied {
                            AppSystemSettings.open()
                        } else {
                            tester.requestAuthorization()
                        }
                    } label: {
                        Label(
                            tester.permissionDenied
                                ? "Mở Cài đặt thông báo"
                                : "Xin quyền thông báo",
                            systemImage: "bell"
                        )
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    }
                }
                Button {
                    AppSystemSettings.open()
                } label: {
                    Label("Mở Cài đặt iOS", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }

            Section("Checklist LiveContainer / Huawei Health") {
                checklistRow("LiveContainer: bật \"Fix Local Notifications\" cho Hmap")
                checklistRow("LiveContainer: cấp quyền thông báo trong Cài đặt iOS")
                checklistRow("Huawei Health: bật thông báo trong Cài đặt iOS")
                checklistRow("Huawei Health: band 9 đã kết nối và cho phép thông báo ứng dụng")
                checklistRow("Tắt Tập trung / im lặng khi thử thông báo")
            }

            Section("Trạng thái hiện tại") {
                Text("Dẫn đường: \(stateText)")
                    .frame(minHeight: 52)
                Text(nav.preciseLocation ? "Vị trí: chính xác" : "Vị trí: gần đúng")
                    .foregroundStyle(nav.preciseLocation ? Color.gray : Color.red)
            }
        }
        .navigationTitle("Chẩn đoán")
        .onAppear {
            location.refresh()
            tester.refreshAuthorization()
            nav.refreshResumableTrip()
        }
    }

    private var locationAuthorized: Bool {
        location.status == .authorizedWhenInUse || location.status == .authorizedAlways
    }

    private var locationText: String {
        switch location.status {
        case .authorizedAlways:
            return "Đã cấp (Luôn)"
        case .authorizedWhenInUse:
            return "Đã cấp (Khi dùng app)"
        case .denied:
            return "Bị từ chối"
        case .restricted:
            return "Bị hạn chế"
        case .notDetermined:
            return "Chưa hỏi"
        @unknown default:
            return "Không xác định"
        }
    }

    private var notificationText: String {
        if tester.authorized { return "Đã cấp" }
        if tester.permissionDenied { return "Bị từ chối" }
        return "Chưa cấp"
    }

    private var accuracyText: String {
        guard let accuracy = nav.accuracy else { return "Chưa có" }
        return "±\(Int(accuracy.rounded())) m"
    }

    private var accuracyOK: Bool {
        guard let accuracy = nav.accuracy else { return false }
        return accuracy >= 0 && accuracy <= 65
    }

    private var stateText: String {
        switch nav.state {
        case .idle:
            return "Chờ chọn đích"
        case .routing:
            return "Đang tính tuyến"
        case .preview:
            return "Xem trước tuyến"
        case .navigating:
            return nav.simulating ? "Đang dẫn đường (mô phỏng)" : "Đang dẫn đường"
        case .arrived:
            return "Đã đến nơi"
        }
    }

    private func statusRow(title: String, value: String, ok: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                Text(value)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ok ? Color.green : Color.red)
            }
            Spacer(minLength: 0)
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(ok ? Color.green : Color.red)
        }
        .frame(minHeight: 52)
    }

    private func checklistRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.square")
                .foregroundStyle(.secondary)
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }
}
