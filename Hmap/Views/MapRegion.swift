import Foundation
import CoreLocation
import MapKit

/// Tính vùng bản đồ vừa đủ bao trọn danh sách toạ độ.
enum MapRegion {
    static func fitting(
        _ coords: [CLLocationCoordinate2D],
        padding: Double = 1.35,
        minSpan: Double = 0.01
    ) -> MKCoordinateRegion? {
        guard let first = coords.first else { return nil }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for c in coords.dropFirst() {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * padding, minSpan),
            longitudeDelta: max((maxLon - minLon) * padding, minSpan)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}
