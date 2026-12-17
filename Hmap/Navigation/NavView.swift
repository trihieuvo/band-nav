import SwiftUI
import MapKit

struct NavView: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester

    var body: some View {
        NavigationStack {
            Form {
                Section("Điểm đến") {
                    TextField("Tìm địa điểm hoặc địa chỉ", text: $nav.query)
                        .submitLabel(.search)
                        .onSubmit { nav.search() }
                    Button("Tìm") { nav.search() }
                    ForEach(nav.results, id: \.self) { item in
                        Button {
                            nav.select(item)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name ?? "Không tên")
                                Text(item.placemark.title ?? "")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let d = nav.destination {
                        Label(d.name ?? "Đã chọn", systemImage: "mappin.circle.fill")
                    }
                }

                Section("Phương tiện") {
                    Picker("Phương tiện", selection: $nav.transport) {
                        ForEach(Transport.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text("Mốc báo: \(nav.transport.milestones.map { "\(Int($0)) m" }.joined(separator: ", "))")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Chạy") {
                    Button("Bắt đầu dẫn đường") { begin(simulate: false) }
                        .disabled(nav.destination == nil || nav.state == .routing)
                    Button("Mô phỏng chạy dọc tuyến") { begin(simulate: true) }
                        .disabled(nav.destination == nil || nav.state == .routing)
                    Stepper("Tốc độ mô phỏng \(Int(nav.simSpeed)) m/s", value: $nav.simSpeed, in: 5...60, step: 5)
                    Button("Dừng", role: .destructive) { nav.stop() }
                        .disabled(nav.state == .idle)
                }

                Section("Trạng thái") {
                    HStack(spacing: 16) {
                        Text(nav.glyph).font(.system(size: 56))
                        VStack(alignment: .leading) {
                            Text(nav.distanceText).font(.title2)
                            Text(nav.instruction).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Text(nav.summary).font(.footnote)
                }

                Section("Nhật ký") {
                    ForEach(Array(nav.log.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.system(.caption, design: .monospaced))
                    }
                }
            }
            .navigationTitle("Dẫn đường")
            .onAppear {
                nav.tester = tester
                nav.prepare()
            }
        }
    }

    private func begin(simulate: Bool) {
        if !tester.authorized { tester.requestAuthorization() }
        nav.start(simulate: simulate)
    }
}
