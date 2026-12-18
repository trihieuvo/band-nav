import SwiftUI

/// Cài đặt › Nâng cao: mô phỏng, nhật ký, phòng thử Band 9.
struct AdvancedView: View {
    var body: some View {
        List {
            Section {
                NavigationLink {
                    SimulationView()
                } label: {
                    Label("Mô phỏng", systemImage: "play.circle")
                        .frame(minHeight: 52)
                }
                NavigationLink {
                    LogView()
                } label: {
                    Label("Nhật ký", systemImage: "list.bullet")
                        .frame(minHeight: 52)
                }
                NavigationLink {
                    BandTestView()
                } label: {
                    Label("Phòng thử Band 9", systemImage: "bell")
                        .frame(minHeight: 52)
                }
            } header: {
                Text("Công cụ")
            } footer: {
                Text("Mô phỏng chạy thử tuyến trên bản đồ mà không cần GPS; phòng thử gửi thông báo mẫu tới band.")
            }
        }
        .navigationTitle("Nâng cao")
    }
}
