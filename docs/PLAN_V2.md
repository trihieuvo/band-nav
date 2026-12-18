# Hmap v2: đặc tả và phân công

App iOS 17+ SwiftUI, XcodeGen (`project.yml`), build trên CI macOS (máy phát triển không có Swift).
Dẫn đường xe máy, gửi thông báo cục bộ sang Huawei Band 9. Đọc `docs/KY_TU_BAND9.md` trước.

## Tính năng (làm toàn bộ 1–18)

1. State machine: `idle → routing → preview → navigating → arrived`. Bấm Dừng khi đang tính tuyến phải huỷ task (không tự chạy lại). Reroute lỗi (mất mạng) giữ nguyên chuyến và thử lại sau. Từ chối quyền / lỗi GPS khi đang chờ vị trí không được kẹt ở `routing`. Lỗi đặt `state = .idle` phải dừng GPS và BackgroundKeeper.
2. Đang đi: không đổi đích, không tìm kiếm, không đổi phương tiện.
3. Đến nơi gọi `keeper.stop()`; camera theo cả lat và lon; bỏ mẫu `horizontalAccuracy` < 0 hoặc > 65 m khi đang đi. Mô phỏng không bật keeper/GPS nền không cần thiết.
4. Lỗi hiện rõ trên UI (`errorMessage`): mạng, không có tuyến, quyền vị trí/thông báo.
5. Không nuốt mốc gần (khoảng chờ tối thiểu không chặn mốc cuối); `threadIdentifier = "hmap-nav"`; xoá thông báo cũ của app (giữ 1–2 cái mới nhất, xoá hết khi dừng/đến nơi nếu bật dọn). Màn thử không dùng ký tự `↱`.
6. Xe máy: `highwayPreference = .avoid`, `requestsAlternateRoutes = true`, cảnh báo khi tuyến `hasHighways`; tuỳ chọn tránh thu phí.
7. UI mới: bỏ `TabView`; bản đồ toàn màn hình; 4 màn: Chọn đích, Xem trước (chọn tuyến), Đang đi (mũi tên ≥60pt, khoảng cách lớn, nút Kết thúc có xác nhận, nút về vị trí/toàn tuyến), Cài đặt (sheet). Thao tác một tay, nút ≥52pt, Dynamic Type.
8. Gợi ý khi gõ (`MKLocalSearchCompleter`), lưu Nhà / Cơ quan / 5 điểm gần đây, nhấn giữ để ghim (bỏ chạm một lần).
9. Quãng còn lại, thời gian còn lại, giờ đến cập nhật liên tục.
10. Mốc báo theo tốc độ (thời gian tới chỗ rẽ, có sàn khoảng cách), tối đa 3 lần mỗi ngã rẽ, không lặp khi đứng yên; body rút gọn tên đường.
11. Màn chẩn đoán quyền (vị trí, vị trí chính xác, thông báo) + checklist LiveContainer / Huawei Health + nút mở Cài đặt.
12. Mô phỏng, nhật ký, phòng thử Band 9 nằm trong Cài đặt › Nâng cao.
13. Giữ màn hình sáng khi đi; giao diện Hệ thống/Tối.
14. App bị kill giữa chuyến: mở lại hỏi tiếp tục (lưu đích + phương tiện; xoá khi dừng/đến nơi; bỏ qua nếu quá 6 giờ).
15. Giọng nói tiếng Việt (`AVSpeechSynthesizer`, `vi-VN`, duck nhạc, mặc định tắt), không làm hỏng BackgroundKeeper.
16. "Sau đó: ← …" khi hai ngã rẽ cách nhau < 150 m (UI và body thông báo).
17. Phòng thử: gửi mẫu tiêu đề/nội dung dài 15/25/35/50 ký tự có đánh số vị trí, có dấu tiếng Việt.
18. Chọn đoạn tuyến có xét `course` (chỉ khi tốc độ > 3 m/s và course hợp lệ) để tránh nhầm đường song song/quay đầu.

Tiêu đề/nội dung thông báo chỉ dùng ký tự band vẽ được (mũi tên `← → ↑ ↓ ↖ ↗ ↘ ↙`, `◎`, `★`, `○`), không emoji.

## Phân công (mỗi luồng CHỈ sửa file của mình)

### Luồng A: lõi dẫn đường
`Hmap/Navigation/{NavigationEngine,Route,Geo}.swift`, `NavigationCore.swift` (mới, logic thuần), `RouteFormatter.swift` (mới), `Hmap/NotificationTester.swift`, `Hmap/BackgroundKeeper.swift`, `HmapTests/**` (mới), `project.yml` (target `HmapTests`, mô tả quyền tiếng Việt cho dùng thật), `.github/workflows/build-ios.yml` (chạy test trên simulator trước khi build IPA; giữ nguyên bước đóng gói và release).
Không sửa `NavView.swift`, `ContentView.swift`, `HmapApp.swift` (luồng UI làm sau). Ghi API công khai cho UI bằng doc comment trong `NavigationEngine.swift`.

### Luồng B: dịch vụ
Chỉ tạo file trong `Hmap/Services/`. Không sửa file có sẵn. API bắt buộc (luồng A dùng đúng tên này):

```swift
enum SettingsKey { static let avoidTolls, bandEnabled, speedBasedMilestones, muteNotificationSound,
                   cleanupNotifications, keepScreenOn, forceDark, voiceEnabled, avoidHighways: String }
struct AppSettings {  // đọc/ghi UserDefaults, khoá = SettingsKey (dùng được với @AppStorage)
    static func registerDefaults()   // true: avoidHighways, bandEnabled, speedBasedMilestones, cleanupNotifications, keepScreenOn
    static var avoidHighways, avoidTolls, bandEnabled, speedBasedMilestones,
               muteNotificationSound, cleanupNotifications, keepScreenOn, forceDark, voiceEnabled: Bool { get }
}
struct SavedPlace: Codable, Identifiable, Hashable { var id: UUID; var name: String; var address: String; var latitude, longitude: Double
    var coordinate: CLLocationCoordinate2D; var mapItem: MKMapItem }
struct PendingTrip: Codable { var place: SavedPlace; var transport: String /* Transport.rawValue */; var date: Date }
@MainActor final class PlaceStore: ObservableObject {
    static let shared: PlaceStore
    init(defaults: UserDefaults = .standard)
    @Published private(set) var home: SavedPlace?; work: SavedPlace?; recents: [SavedPlace] // tối đa 5, mới nhất trước, không trùng (< 30 m)
    func setHome(_ p: SavedPlace?); func setWork(_ p: SavedPlace?); func addRecent(_ p: SavedPlace); func clearRecents()
    func savePendingTrip(_ t: PendingTrip); func clearPendingTrip(); func pendingTrip(now: Date = Date()) -> PendingTrip? // nil nếu > 6 giờ
}
@MainActor final class SearchCompleter: NSObject, ObservableObject {
    @Published var query: String            // gán là cập nhật gợi ý
    @Published private(set) var suggestions: [MKLocalSearchCompletion]; errorMessage: String?
    func setRegion(around c: CLLocationCoordinate2D)   // chỉ ưu tiên vùng, không giới hạn cứng
    func resolve(_ c: MKLocalSearchCompletion) async throws -> SavedPlace
    func clear()
}
@MainActor final class SpeechAnnouncer { static let shared: SpeechAnnouncer; func speak(_ text: String); func stop() }
```
`SpeechAnnouncer.speak` không tự kiểm tra cài đặt (bên gọi kiểm tra). Audio session của nó phải tương thích với `BackgroundKeeper` (`.playback`, `.mixWithOthers`; thêm `.duckOthers` khi đọc rồi trả lại).

### Luồng C (sau A và B): giao diện
`Hmap/Views/**` (mới), `Hmap/Navigation/NavView.swift`, `Hmap/ContentView.swift`, `Hmap/HmapApp.swift`.

## Quy tắc chung
Không commit, không push, không mở subagent. Swift 5 mode. Chuỗi hiển thị tiếng Việt. Không thêm thư viện ngoài.
