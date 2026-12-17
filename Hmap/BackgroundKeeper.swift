import Foundation
import CoreLocation

/// Phép thử 4: giữ app chạy nền bằng cập nhật vị trí, và gửi thông báo đều đặn.
@MainActor
final class BackgroundKeeper: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var running = false
    @Published var sent = 0
    @Published var status = "Chưa chạy"

    private let manager = CLLocationManager()
    private var task: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
    }

    func start(minutes: Int, interval: TimeInterval, send: @escaping @MainActor (Int) -> Void) {
        stop()
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        running = true
        sent = 0
        status = "Đang chạy \(minutes) phút"
        let total = max(1, Int(Double(minutes) * 60 / interval))
        task = Task { [weak self] in
            for i in 1...total {
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                if Task.isCancelled { return }
                guard let self else { return }
                send(i)
                self.sent = i
            }
            self?.stop()
            self?.status = "Xong"
        }
    }

    func stop() {
        task?.cancel()
        manager.stopUpdatingLocation()
        running = false
        if status == "Đang chạy" || status.hasPrefix("Đang chạy") { status = "Đã dừng" }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
