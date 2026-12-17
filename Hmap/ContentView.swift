import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var tester: NotificationTester
    @EnvironmentObject private var keeper: BackgroundKeeper

    @State private var delay: Double = 0
    @State private var sameID = true
    @State private var removeFirst = false
    @State private var interval: Double = 8
    @State private var bgMinutes = 15
    @State private var bgInterval: Double = 20

    private let columns = [GridItem(.adaptive(minimum: 56))]

    var body: some View {
        NavigationStack {
            Form {
                Section("0. Quyền") {
                    HStack {
                        Text(tester.authorized ? "Thông báo: đã cấp" : "Thông báo: chưa cấp")
                        Spacer()
                        Button("Xin quyền") { tester.requestAuthorization() }
                    }
                    Picker("Gửi sau", selection: $delay) {
                        Text("Ngay").tag(0.0)
                        Text("10 giây").tag(10.0)
                        Text("30 giây").tag(30.0)
                        Text("60 giây").tag(60.0)
                    }
                    Text("Chọn 10–60 giây rồi khoá máy để thử phép thử 3 (iPhone khoá).")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("1. Ký tự band vẽ được") {
                    Button("Gửi tất cả ký tự trong 1 thông báo") { tester.sendAllGlyphs(delay: delay) }
                    Text("Đã xác nhận").font(.caption).foregroundStyle(.secondary)
                    glyphGrid(Glyphs.confirmed)
                    Text("Ứng viên vòng 2 (thử xem band hiện được không)").font(.caption).foregroundStyle(.secondary)
                    glyphGrid(Glyphs.candidates)
                    Text("Chạm từng ký tự để gửi riêng. Xem band hiện chữ, hiện màu hay ô vuông.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("2. Cùng identifier có thay chữ cũ không") {
                    Toggle("Dùng cùng identifier", isOn: $sameID)
                    Toggle("Xoá thông báo cũ trước khi gửi", isOn: $removeFirst)
                    Stepper("Cách nhau \(Int(interval)) giây", value: $interval, in: 3...30)
                    HStack {
                        Button("Chạy 500→200→80→30 m") {
                            tester.runCountdown(sameIdentifier: sameID, removeBeforeSend: removeFirst, interval: interval)
                        }
                        Spacer()
                        Button("Dừng", role: .destructive) { tester.stopCountdown() }
                    }
                }

                Section("5. Không rung / im lặng") {
                    Button("A. Bình thường (có âm)") { tester.sendQuiet(.normal, delay: delay) }
                    Button("B. Không âm (active)") { tester.sendQuiet(.noSound, delay: delay) }
                    Button("C. Passive (không âm)") { tester.sendQuiet(.passive, delay: delay) }
                    Text("Chọn \"Gửi sau\" 10 giây, bấm một nút, rồi khoá máy. Xem band có rung, sáng màn hình hay chỉ hiện lặng lẽ. Bấm lần lượt A, B, C cách nhau vài giây.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("4. Chạy nền khi di chuyển") {
                    Stepper("Thời lượng \(bgMinutes) phút", value: $bgMinutes, in: 1...30)
                    Stepper("Gửi mỗi \(Int(bgInterval)) giây", value: $bgInterval, in: 10...60, step: 5)
                    HStack {
                        Button(keeper.running ? "Đang chạy…" : "Bắt đầu") {
                            keeper.start(minutes: bgMinutes, interval: bgInterval) { n in
                                tester.send(
                                    title: "↱ Thử nền #\(n)",
                                    body: "Rẽ phải sau \(max(30, 500 - n * 30)) m",
                                    identifier: "hmap-bg"
                                )
                            }
                        }
                        .disabled(keeper.running)
                        Spacer()
                        Button("Dừng", role: .destructive) { keeper.stop() }
                    }
                    Text("\(keeper.status) · đã gửi \(keeper.sent)").font(.footnote)
                    Text("Bấm Bắt đầu, khoá máy, đi bộ hoặc đi xe. Cấp quyền vị trí khi được hỏi.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Nhật ký") {
                    Button("Xoá thông báo đã gửi", role: .destructive) { tester.clearDelivered() }
                    ForEach(Array(tester.log.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.system(.caption, design: .monospaced))
                    }
                }
            }
            .navigationTitle("Hmap")
            .onAppear { tester.refreshAuthorization() }
        }
    }

    private func glyphGrid(_ list: [Glyph]) -> some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(list) { glyph in
                Button(glyph.symbol) { tester.sendGlyph(glyph, delay: delay) }
                    .font(.title2)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                    .buttonStyle(.plain)
            }
        }
    }
}
