import Foundation
import Combine
import CoreLocation

/// Theo dõi trạng thái quyền vị trí và vị trí chính xác cho màn chẩn đoán.
@MainActor
final class LocationPermissionModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status: CLAuthorizationStatus = .notDetermined
    @Published private(set) var precise = true

    private let manager: CLLocationManager

    override init() {
        let m = CLLocationManager()
        self.manager = m
        super.init()
        m.delegate = self
        refresh()
    }

    func request() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    func refresh() {
        status = manager.authorizationStatus
        precise = manager.accuracyAuthorization == .fullAccuracy
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        let newPrecise = manager.accuracyAuthorization == .fullAccuracy
        Task { @MainActor [weak self] in
            self?.status = newStatus
            self?.precise = newPrecise
        }
    }
}
