import Foundation
import CoreLocation
import MapKit

enum Transport: String, CaseIterable, Identifiable {
    case motorbike = "Xe máy"
    case car = "Ô tô"
    case walking = "Đi bộ"

    var id: String { rawValue }

    var mapKit: MKDirectionsTransportType { self == .walking ? .walking : .automobile }

    /// Mốc khoảng cách (m) gửi thông báo, từ xa tới gần.
    var milestones: [Double] { self == .walking ? [100, 50, 20] : [500, 200, 80, 30] }
}

struct NavLeg {
    let instruction: String
    let distance: Double
    let coords: [CLLocationCoordinate2D]
    /// Việc cần làm khi hết đoạn này (rẽ vào đoạn kế tiếp).
    let endManeuver: Maneuver
    let endText: String
}

struct NavRoute {
    let legs: [NavLeg]
    let coords: [CLLocationCoordinate2D]
    let distance: Double
    let expectedTravelTime: TimeInterval
}

enum RouterError: LocalizedError {
    case noRoute
    var errorDescription: String? { "Không tìm được tuyến đường" }
}

/// Lấy tuyến từ Apple MapKit (miễn phí, không cần khoá API). Tách riêng để sau này đổi sang OSRM nếu cần.
struct MapKitRouter {
    func route(from: CLLocationCoordinate2D, to destination: MKMapItem, transport: Transport) async throws -> NavRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = destination
        request.transportType = transport.mapKit
        request.requestsAlternateRoutes = false
        let response = try await MKDirections(request: request).calculate()
        guard let route = response.routes.first else { throw RouterError.noRoute }
        return Self.build(route)
    }

    static func build(_ route: MKRoute) -> NavRoute {
        let raw = route.steps.filter { $0.polyline.pointCount >= 2 }
        var legs: [NavLeg] = []
        for (i, step) in raw.enumerated() {
            let coords = step.polyline.coordinates
            let dist = Geo.length(coords)
            if i == raw.count - 1 {
                legs.append(NavLeg(instruction: step.instructions, distance: dist, coords: coords,
                                   endManeuver: .arrive, endText: "Đến nơi"))
                break
            }
            let next = raw[i + 1]
            if Geo.isArrival(next.instructions) {
                legs.append(NavLeg(instruction: step.instructions, distance: dist, coords: coords,
                                   endManeuver: .arrive, endText: "Đến nơi"))
                break
            }
            let m = Geo.maneuver(incoming: coords, outgoing: next.polyline.coordinates, text: next.instructions)
            let text = (next.instructions.isEmpty || m == .uTurn) ? m.fallbackText : next.instructions
            legs.append(NavLeg(instruction: step.instructions, distance: dist, coords: coords,
                               endManeuver: m, endText: text))
        }
        return NavRoute(
            legs: legs,
            coords: legs.flatMap { $0.coords },
            distance: route.distance,
            expectedTravelTime: route.expectedTravelTime
        )
    }
}
