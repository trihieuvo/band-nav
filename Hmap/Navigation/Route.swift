import Foundation
import CoreLocation
import MapKit

enum Transport: String, CaseIterable, Identifiable {
    case motorbike = "Xe máy"
    case car = "Ô tô"
    case walking = "Đi bộ"

    var id: String { rawValue }

    var mapKit: MKDirectionsTransportType { self == .walking ? .walking : .automobile }

    /// Mốc khoảng cách (m) gửi thông báo khi tắt mốc theo tốc độ, từ xa tới gần.
    /// Tối đa 3 mốc mỗi ngã rẽ.
    var milestones: [Double] { self == .walking ? [100, 50, 20] : [500, 200, 30] }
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
    var hasHighways: Bool = false
    var hasTolls: Bool = false
    var name: String = ""

    /// Tổng độ dài theo polyline của các đoạn (dùng để tính quãng/thời gian còn lại).
    var polylineLength: Double {
        legs.reduce(0) { $0 + Geo.length($1.coords) }
    }
}

enum RouterError: LocalizedError {
    case noRoute
    var errorDescription: String? { "Không tìm được tuyến đường" }
}

/// Quy tắc nhận bước kế tiếp là bước "đến nơi" thay cho một ngã rẽ.
enum RouteStepPolicy {
    /// Độ dài (m) tối đa để coi một bước đến nơi là bước rất ngắn.
    static let veryShortStepLength = 15.0

    /// Chỉ bỏ bước kế (gộp thành kết thúc đến nơi) khi nó là bước cuối hoặc rất ngắn.
    static func treatsNextAsArrival(isFinalStep: Bool, nextLength: Double) -> Bool {
        isFinalStep || nextLength < veryShortStepLength
    }
}

/// Lấy tuyến từ Apple MapKit (miễn phí, không cần khoá API). Tách riêng để sau này đổi sang OSRM nếu cần.
struct MapKitRouter {
    /// Lấy danh sách tuyến (tuyến đầu tiên là gợi ý tốt nhất của MapKit).
    func routes(
        from: CLLocationCoordinate2D,
        to destination: MKMapItem,
        transport: Transport,
        avoidHighways: Bool,
        avoidTolls: Bool,
        alternateRoutes: Bool
    ) async throws -> [NavRoute] {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = destination
        request.transportType = transport.mapKit
        request.requestsAlternateRoutes = alternateRoutes
        if transport == .walking {
            request.highwayPreference = .any
            request.tollPreference = .any
        } else {
            // Xe máy luôn tránh cao tốc; ô tô theo tuỳ chọn tránh cao tốc.
            request.highwayPreference = (transport == .motorbike || avoidHighways) ? .avoid : .any
            request.tollPreference = avoidTolls ? .avoid : .any
        }
        let response = try await MKDirections(request: request).calculate()
        let routes = response.routes.map(Self.build)
        guard !routes.isEmpty else { throw RouterError.noRoute }
        return routes
    }

    /// Lấy một tuyến duy nhất (giữ API cũ).
    func route(from: CLLocationCoordinate2D, to destination: MKMapItem, transport: Transport) async throws -> NavRoute {
        let routes = try await routes(
            from: from,
            to: destination,
            transport: transport,
            avoidHighways: transport == .motorbike,
            avoidTolls: false,
            alternateRoutes: false
        )
        guard let first = routes.first else { throw RouterError.noRoute }
        return first
    }

    static func build(_ route: MKRoute) -> NavRoute {
        let raw = route.steps.filter { $0.polyline.pointCount >= 2 }
        var legs: [NavLeg] = []
        if raw.isEmpty {
            let coords = route.polyline.coordinates
            if coords.count >= 2 {
                legs.append(
                    NavLeg(
                        instruction: "",
                        distance: Geo.length(coords),
                        coords: coords,
                        endManeuver: .arrive,
                        endText: "Đến nơi"
                    )
                )
            }
        }
        for (i, step) in raw.enumerated() {
            let coords = step.polyline.coordinates
            let dist = Geo.length(coords)
            if i == raw.count - 1 {
                legs.append(NavLeg(instruction: step.instructions, distance: dist, coords: coords,
                                   endManeuver: .arrive, endText: "Đến nơi"))
                break
            }
            let next = raw[i + 1]
            let nextLength = Geo.length(next.polyline.coordinates)
            if Geo.isArrival(next.instructions),
               RouteStepPolicy.treatsNextAsArrival(
                   isFinalStep: i + 1 == raw.count - 1,
                   nextLength: nextLength
               ) {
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
            expectedTravelTime: route.expectedTravelTime,
            hasHighways: route.hasHighways,
            hasTolls: route.hasTolls,
            name: route.name
        )
    }
}
