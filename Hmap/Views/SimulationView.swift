import SwiftUI

/// Điều khiển tốc độ và bắt đầu/dừng mô phỏng.
struct SimulationView: View {
    @EnvironmentObject private var nav: NavigationEngine

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tốc độ: \(Int(nav.simSpeed.rounded())) m/s (~\(Int((nav.simSpeed * 3.6).rounded())) km/h)")
                        .font(.headline)
                    Slider(
                        value: Binding(
                            get: { nav.simSpeed },
                            set: { nav.simSpeed = $0 }
                        ),
                        in: 3...30,
                        step: 1
                    )
                    .frame(minHeight: 52)
                }
            } header: {
                Text("Tốc độ mô phỏng")
            }

            Section {
                if let destination = nav.destination {
                    Text("Đích: \(destination.name ?? "Đã chọn")")
                } else {
                    Text("Chưa chọn đích. Hãy đóng Cài đặt và chọn đích trên bản đồ trước.")
                        .foregroundStyle(.secondary)
                }
                Button {
                    nav.start(simulate: true)
                } label: {
                    Label("Bắt đầu mô phỏng", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(PrimaryBigButtonStyle())
                .disabled(nav.destination == nil || nav.state != .idle)

                Button(role: .destructive) {
                    nav.stop()
                } label: {
                    Label("Dừng", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(SecondaryBigButtonStyle())
                .disabled(nav.state == .idle)
            } header: {
                Text("Điều khiển")
            } footer: {
                Text("Sau khi bắt đầu, tuyến dừng ở bước Xem trước để chọn tuyến rồi bấm Bắt đầu dẫn đường. Vuốt xuống Cài đặt để xem bản đồ.")
            }

            Section("Trạng thái") {
                Text(stateText)
                if nav.simulating {
                    Text("Đang mô phỏng")
                        .foregroundStyle(.green)
                }
            }
        }
        .navigationTitle("Mô phỏng")
    }

    private var stateText: String {
        switch nav.state {
        case .idle:
            return "Chưa chạy"
        case .routing:
            return "Đang tính tuyến"
        case .preview:
            return "Xem trước tuyến"
        case .navigating:
            return "Đang dẫn đường"
        case .arrived:
            return "Đã đến nơi"
        }
    }
}
