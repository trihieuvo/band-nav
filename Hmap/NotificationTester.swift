import Foundation
import UserNotifications

@MainActor
final class NotificationTester: ObservableObject {
    static let navigationThreadIdentifier = "hmap-nav"
    static let maxKeptNotifications = 2
    static let sampleLengths = NavigationCore.sampleNotificationLengths

    @Published var authorized = false
    @Published var permissionDenied = false
    @Published var errorMessage: String?
    @Published var log: [String] = []

    /// Engine đăng ký để đưa lỗi quyền thông báo lên `NavigationEngine.errorMessage`.
    var onPermissionDenied: (@MainActor () -> Void)?

    private let center = UNUserNotificationCenter.current()
    private var countdownTask: Task<Void, Never>?

    init() {
        AppSettings.registerDefaults()
    }

    func requestAuthorization() {
        Task {
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                authorized = granted
                permissionDenied = !granted
                if granted {
                    if errorMessage == NavigationCore.notificationPermissionMessage {
                        errorMessage = nil
                    }
                } else {
                    errorMessage = NavigationCore.notificationPermissionMessage
                    onPermissionDenied?()
                }
                add("Quyền thông báo: \(granted ? "đã cấp" : "người dùng từ chối")")
            } catch {
                let e = error as NSError
                errorMessage = "Xin quyền thông báo lỗi: \(e.localizedDescription)"
                add("Xin quyền LỖI: \(e.domain) code=\(e.code) \(e.localizedDescription)")
            }
        }
    }

    func refreshAuthorization() {
        Task {
            let settings = await center.notificationSettings()
            let status = settings.authorizationStatus
            authorized = status == .authorized || status == .provisional || status == .ephemeral
            permissionDenied = status == .denied
            if permissionDenied {
                errorMessage = NavigationCore.notificationPermissionMessage
                onPermissionDenied?()
            } else if authorized, errorMessage == NavigationCore.notificationPermissionMessage {
                errorMessage = nil
            }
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
        level: UNNotificationInterruptionLevel = .active,
        threadIdentifier: String = "hmap-nav",
        cleanupOld: Bool = true,
        completion: (@MainActor () -> Void)? = nil
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = sound ? .default : nil
        content.interruptionLevel = level
        content.threadIdentifier = threadIdentifier
        let trigger = delay > 0 ? UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false) : nil
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request) { [weak self] error in
            Task { @MainActor in
                guard let self else {
                    completion?()
                    return
                }
                let state = error.map { "lỗi \($0.localizedDescription)" } ?? "đã gửi"
                self.add("\(title) | \(body) | id=\(identifier.prefix(8)) → \(state)")
                if let error {
                    self.errorMessage = "Gửi thông báo lỗi: \(error.localizedDescription)"
                    completion?()
                    return
                }
                if cleanupOld && AppSettings.cleanupNotifications {
                    self.cleanupOldNotifications()
                }
                completion?()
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
                // Dùng → đã xác nhận band 9 vẽ được (không dùng ký tự góc vuông).
                self.send(
                    title: "→ Rẽ phải sau \(step)",
                    body: "Đường Nguyễn Huệ",
                    identifier: sameIdentifier ? fixedID : UUID().uuidString,
                    cleanupOld: false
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

    // MARK: - Phép thử 17: mẫu độ dài 15/25/35/50 ký tự

    /// Gửi 4 thông báo, mỗi thông báo có tiêu đề và nội dung dài đúng 15/25/35/50 ký tự,
    /// có dấu tiếng Việt và đánh số vị trí mỗi 5 ký tự, cách nhau 3 giây.
    func sendLengthSamples(delay: TimeInterval = 0) {
        let delays = NavigationCore.sampleDelays(baseDelay: delay, count: Self.sampleLengths.count)
        for (index, length) in Self.sampleLengths.enumerated() {
            let title = NavigationCore.sampleNotificationText(length: length, variant: index * 2)
            let body = NavigationCore.sampleNotificationText(length: length, variant: index * 2 + 1)
            send(title: title, body: body, delay: delays[index], cleanupOld: false)
        }
        add("Đã xếp lịch mẫu tiêu đề/nội dung 15/25/35/50 ký tự, cách nhau 3 giây")
    }

    /// Alias dễ đọc cho UI.
    func sendSampleLengths(delay: TimeInterval = 0) {
        sendLengthSamples(delay: delay)
    }

    // MARK: - Dọn thông báo

    /// Giữ tối đa `maxKeptNotifications` thông báo mới nhất của app (thread "hmap-nav").
    private func cleanupOldNotifications() {
        let keep = Self.maxKeptNotifications
        let center = self.center
        let thread = NotificationTester.navigationThreadIdentifier
        Task {
            // Chờ thông báo vừa gửi vào danh sách đã hiển thị rồi mới cắt bớt cũ.
            try? await Task.sleep(nanoseconds: 300_000_000)
            center.getDeliveredNotifications { notifications in
                let mine = notifications
                    .filter { $0.request.content.threadIdentifier == thread }
                    .sorted { $0.date > $1.date }
                guard mine.count > keep else { return }
                let ids = mine.dropFirst(keep).map { $0.request.identifier }
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
        }
    }

    /// Xoá hết thông báo điều hướng đã gửi nếu bật cài đặt dọn tự động.
    /// `completion` chạy trên main sau khi xoá xong (dùng để gửi thông báo đến nơi sau khi dọn).
    func clearNavigationNotifications(completion: (@MainActor () -> Void)? = nil) {
        guard AppSettings.cleanupNotifications else {
            completion?()
            return
        }
        let center = self.center
        let thread = NotificationTester.navigationThreadIdentifier
        center.getDeliveredNotifications { notifications in
            let ids = notifications
                .filter { $0.request.content.threadIdentifier == thread }
                .map { $0.request.identifier }
            if !ids.isEmpty {
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
            if let completion {
                Task { @MainActor in completion() }
            }
        }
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
