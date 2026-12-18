import Foundation
import CoreLocation
import MapKit

/// Địa điểm đã lưu (Nhà, Cơ quan, gần đây).
/// Chỉ lưu dữ liệu thuần để Codable/Hashable được; `coordinate` và `mapItem`
/// được dựng lại từ toạ độ khi cần.
struct SavedPlace: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var address: String
    var latitude: Double
    var longitude: Double

    init(id: UUID = UUID(), name: String, address: String, latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
    }

    init(id: UUID = UUID(), name: String, address: String, coordinate: CLLocationCoordinate2D) {
        self.init(
            id: id,
            name: name,
            address: address,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
    }

    init(mapItem: MKMapItem, fallbackName: String = "Điểm đã chọn", fallbackAddress: String = "") {
        let coord = mapItem.placemark.coordinate
        let rawName = (mapItem.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let name = rawName.isEmpty ? fallbackName : rawName
        let formatted = Self.formatAddress(mapItem.placemark)
        let address = formatted.isEmpty ? fallbackAddress : formatted
        self.init(
            name: name.isEmpty ? "Điểm đã chọn" : name,
            address: address,
            latitude: coord.latitude,
            longitude: coord.longitude
        )
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var mapItem: MKMapItem {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = name
        return item
    }

    private static func formatAddress(_ placemark: CLPlacemark) -> String {
        var parts: [String] = []
        if let street = placemark.thoroughfare, !street.isEmpty {
            if let number = placemark.subThoroughfare, !number.isEmpty {
                parts.append("\(number) \(street)")
            } else {
                parts.append(street)
            }
        }
        let extra = [placemark.subLocality, placemark.locality, placemark.administrativeArea]
        for item in extra {
            if let item, !item.isEmpty, !parts.contains(item) {
                parts.append(item)
            }
        }
        return parts.joined(separator: ", ")
    }
}
