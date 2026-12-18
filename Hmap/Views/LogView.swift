import SwiftUI

/// Nhật ký dẫn đường và nhật ký thông báo.
struct LogView: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester

    @State private var selection = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("Loại nhật ký", selection: $selection) {
                Text("Dẫn đường").tag(0)
                Text("Thông báo").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 52)

            if lines.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "list.bullet")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("Chưa có nhật ký")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(Array(lines.indices), id: \.self) { index in
                        Text(lines[index])
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
                .listStyle(.plain)
            }

            Button(role: .destructive) {
                if selection == 0 {
                    nav.log.removeAll()
                } else {
                    tester.log.removeAll()
                }
            } label: {
                Label("Xoá nhật ký đang xem", systemImage: "trash")
            }
            .buttonStyle(SecondaryBigButtonStyle())
            .disabled(lines.isEmpty)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .navigationTitle("Nhật ký")
    }

    private var lines: [String] {
        selection == 0 ? nav.log : tester.log
    }
}
