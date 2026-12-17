import Foundation
import UserNotifications

@MainActor
final class NotificationTester: ObservableObject {
    @Published var authorized = false
    @Published var log: [String] = []

    private let center = UNUserNotificationCenter.current()
    private var countdownTask: Task<Void, Never>?

    func requestAuthorization() {
        Task {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                authorized = granted
                add("Quyền thông báo: \(granted ? "đã cấp" : "người dùng từ chối")")
            } catch {
                let e = error as NSError
                add("Xin quyền LỖI: \(e.domain) code=\(e.code) \(e.localizedDescription)")
            }
        }
    }

    func refreshAuthorization() {
        Task {
            let settings = await center.notificationSettings()
            let status = settings.authorizationStatus
            authorized = status == .authorized || status == .provisional || status == .ephemeral
            add("Trạng thái quyền hiện tại: \(status.rawValue) (0=chưa hỏi,1=từ chối,2=đã cấp)")
        }
    }

    // MARK: - Gửi cơ bản

    /// Gửi một thông báo. `delay` > 0 để thử khi bạn khoá máy.
    func send(
        title: String,
        body: String,
        identifier: String = UUID().uuidString,
        delay: TimeInterval = 0,
        sound: Bool = true,
        level: UNNotificationInterruptionLevel = .active
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = sound ? .default : nil
        content.interruptionLevel = level
        let trigger = delay > 0 ? UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false) : nil
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request) { [weak self] error in
            Task { @MainActor in
                let state = error.map { "lỗi \($0.localizedDescription)" } ?? "đã gửi"
                self?.add("\(title) | \(body) | id=\(identifier.prefix(8)) → \(state)")
            }
        }
    }

    func sendGlyph(_ glyph: Glyph, delay: TimeInterval = 0) {
        send(title: "\(glyph.symbol)  200 m", body: "\(glyph.name)", delay: delay)
    }

    /// Phép thử 1: gom mọi ký tự vào một thông báo để xem band vẽ được ký tự nào.
    func sendAllGlyphs(delay: TimeInterval = 0) {
        let line = Glyphs.all.map(\.symbol).joined(separator: " ")
        send(title: "Thử ký tự", body: line, delay: delay)
    }

    // MARK: - Phép thử 5: không rung / im lặng

    enum QuietMode: String {
        case normal = "A. Bình thường (có âm, active)"
        case noSound = "B. Không âm (active)"
        case passive = "C. Passive (không âm)"
    }

    func sendQuiet(_ mode: QuietMode, delay: TimeInterval) {
        switch mode {
        case .normal:
            send(title: "A ↑ Bình thường", body: "Có âm, mức active", delay: delay)
        case .noSound:
            send(title: "B ↑ Không âm", body: "Không âm, mức active", delay: delay, sound: false)
        case .passive:
            send(title: "C ↑ Passive", body: "Không âm, mức passive", delay: delay, sound: false, level: .passive)
        }
    }

    // MARK: - Phép thử 2: cùng identifier có thay chữ cũ không

    func runCountdown(sameIdentifier: Bool, removeBeforeSend: Bool, interval: TimeInterval) {
        countdownTask?.cancel()
        let steps = ["500 m", "200 m", "80 m", "30 m"]
        let fixedID = "hmap-nav"
        add("Bắt đầu đếm lùi: sameID=\(sameIdentifier), xoá trước=\(removeBeforeSend), cách \(Int(interval))s")
        countdownTask = Task { [weak self] in
            for step in steps {
                if Task.isCancelled { return }
                guard let self else { return }
                if removeBeforeSend {
                    self.center.removeDeliveredNotifications(withIdentifiers: [fixedID])
                }
                self.send(
                    title: "↱ Rẽ phải sau \(step)",
                    body: "Đường Nguyễn Huệ",
                    identifier: sameIdentifier ? fixedID : UUID().uuidString
                )
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
            self?.add("Đếm lùi xong")
        }
    }

    func stopCountdown() {
        countdownTask?.cancel()
        add("Dừng đếm lùi")
    }

    func clearDelivered() {
        center.removeAllDeliveredNotifications()
        center.removeAllPendingNotificationRequests()
        add("Đã xoá thông báo đã gửi và đang chờ")
    }

    func add(_ line: String) {
        let time = Date().formatted(date: .omitted, time: .standard)
        log.insert("[\(time)] \(line)", at: 0)
        if log.count > 200 { log.removeLast() }
    }
}
