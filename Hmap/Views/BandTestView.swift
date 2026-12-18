import SwiftUI

/// Phòng thử Band 9: ký tự, cùng identifier, im lặng, mẫu độ dài 15/25/35/50, nhật ký.
struct BandTestView: View {
    @EnvironmentObject private var tester: NotificationTester

    @State private var delay: Double = 0
    @State private var sameID = true
    @State private var removeFirst = false
    @State private var interval: Double = 8

    var body: some View {
        Form {
            permissionSection
            glyphSection
            countdownSection
            quietSection
            lengthSection
            logSection
        }
        .navigationTitle("Phòng thử Band 9")
        .onAppear { tester.refreshAuthorization() }
    }

    private var permissionSection: some View {
        Section("0. Quyền thông báo") {
            HStack {
                Text(tester.authorized ? "Thông báo: đã cấp" : "Thông báo: chưa cấp")
                Spacer()
                Button("Xin quyền") {
                    tester.requestAuthorization()
                }
                .frame(minWidth: 52, minHeight: 52)
            }
            .frame(minHeight: 52)
            if let message = tester.errorMessage {
                Text(message)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Picker("Gửi sau", selection: $delay) {
                Text("Ngay").tag(0.0)
                Text("10 giây").tag(10.0)
                Text("30 giây").tag(30.0)
                Text("60 giây").tag(60.0)
            }
            .frame(minHeight: 52)
            Text("Chọn 10–60 giây rồi khoá máy để thử thông báo khi iPhone khoá.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var glyphSection: some View {
        Section("1. Ký tự band vẽ được") {
            Button("Gửi tất cả ký tự trong 1 thông báo") {
                tester.sendAllGlyphs(delay: delay)
            }
            .frame(minHeight: 52)
            Text("Đã xác nhận")
                .font(.caption)
                .foregroundStyle(.secondary)
            GlyphGrid(glyphs: Glyphs.confirmed) { glyph in
                tester.sendGlyph(glyph, delay: delay)
            }
            Text("Ứng viên vòng 2 (thử xem band hiện được không)")
                .font(.caption)
                .foregroundStyle(.secondary)
            GlyphGrid(glyphs: Glyphs.candidates) { glyph in
                tester.sendGlyph(glyph, delay: delay)
            }
            Text("Chạm từng ký tự để gửi riêng. Xem band hiện chữ, hiện màu hay ô vuông.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var countdownSection: some View {
        Section("2. Cùng identifier có thay chữ cũ không") {
            Toggle("Dùng cùng identifier", isOn: $sameID)
                .frame(minHeight: 52)
            Toggle("Xoá thông báo cũ trước khi gửi", isOn: $removeFirst)
                .frame(minHeight: 52)
            Stepper("Cách nhau \(Int(interval)) giây", value: $interval, in: 3...30)
                .frame(minHeight: 52)
            Button("Chạy 500→200→80→30 m") {
                tester.runCountdown(sameIdentifier: sameID, removeBeforeSend: removeFirst, interval: interval)
            }
            .frame(minHeight: 52)
            Button("Dừng", role: .destructive) {
                tester.stopCountdown()
            }
            .frame(minHeight: 52)
        }
    }

    private var quietSection: some View {
        Section("3. Không rung / im lặng") {
            Button("A. Bình thường (có âm)") {
                tester.sendQuiet(.normal, delay: delay)
            }
            .frame(minHeight: 52)
            Button("B. Không âm (active)") {
                tester.sendQuiet(.noSound, delay: delay)
            }
            .frame(minHeight: 52)
            Button("C. Passive (không âm)") {
                tester.sendQuiet(.passive, delay: delay)
            }
            .frame(minHeight: 52)
            Text("Chọn \"Gửi sau\" 10 giây, bấm một nút, rồi khoá máy. Xem band có rung, sáng màn hình hay chỉ hiện lặng lẽ. Bấm lần lượt A, B, C cách nhau vài giây.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var lengthSection: some View {
        Section("4. Mẫu độ dài 15 / 25 / 35 / 50 ký tự") {
            Button("Gửi mẫu tiêu đề/nội dung") {
                tester.sendLengthSamples(delay: delay)
            }
            .frame(minHeight: 52)
            Text("Gửi 4 thông báo, mỗi thông báo có tiêu đề và nội dung dài đúng 15/25/35/50 ký tự, đánh số vị trí mỗi 5 ký tự, có dấu tiếng Việt.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var logSection: some View {
        Section("Nhật ký") {
            Button("Xoá thông báo đã gửi", role: .destructive) {
                tester.clearDelivered()
            }
            .frame(minHeight: 52)
            ForEach(Array(tester.log.indices), id: \.self) { index in
                Text(tester.log[index])
                    .font(.system(.caption, design: .monospaced))
            }
        }
    }
}

private struct GlyphGrid: View {
    let glyphs: [Glyph]
    let onTap: (Glyph) -> Void

    private let columns = [GridItem(.adaptive(minimum: 56))]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(glyphs) { glyph in
                Button {
                    onTap(glyph)
                } label: {
                    Text(glyph.symbol)
                        .font(.title2)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(glyph.name)
            }
        }
    }
}
