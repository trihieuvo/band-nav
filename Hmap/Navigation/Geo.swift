import Foundation
import CoreLocation
import MapKit

extension MKPolyline {
    var coordinates: [CLLocationCoordinate2D] {
        var result = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: pointCount)
        getCoordinates(&result, range: NSRange(location: 0, length: pointCount))
        return result
    }
}

enum Maneuver: Equatable {
    case straight, slightLeft, slightRight, left, right, sharpLeft, sharpRight, uTurn, roundabout, arrive

    /// Chỉ dùng ký tự đã xác nhận band hiển thị được (docs/KY_TU_BAND9.md).
    var glyph: String {
        switch self {
        case .straight: return "↑"
        case .slightLeft: return "↖"
        case .slightRight: return "↗"
        case .left: return "←"
        case .right: return "→"
        case .sharpLeft: return "↙"
        case .sharpRight: return "↘"
        case .uTurn: return "↓"
        case .roundabout: return "◎"
        case .arrive: return "★"
        }
    }

    var fallbackText: String {
        switch self {
        case .straight: return "Đi thẳng"
        case .slightLeft: return "Chếch trái"
        case .slightRight: return "Chếch phải"
        case .left: return "Rẽ trái"
        case .right: return "Rẽ phải"
        case .sharpLeft: return "Rẽ gắt trái"
        case .sharpRight: return "Rẽ gắt phải"
        case .uTurn: return "Quay đầu"
        case .roundabout: return "Vòng xuyến"
        case .arrive: return "Đến nơi"
        }
    }
}

enum Geo {
    /// Kết quả chiếu một điểm lên đường. `off` là khoảng lệch thật,
    /// `cost` có thể cộng thêm phạt hướng khi có `course`.
    struct Projection {
        let off: Double
        let remaining: Double
        let cost: Double
        let segmentIndex: Int
        let segmentBearing: Double?
        let headingDifference: Double?
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    /// Hướng từ a sang b, độ, 0...360.
    static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let p1 = a.latitude * .pi / 180, p2 = b.latitude * .pi / 180
        let dl = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        let deg = atan2(y, x) * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Đưa góc về (-180, 180].
    static func normalize(_ degrees: Double) -> Double {
        var x = degrees.truncatingRemainder(dividingBy: 360)
        if x > 180 { x -= 360 }
        if x <= -180 { x += 360 }
        return x
    }

    static func length(_ line: [CLLocationCoordinate2D]) -> Double {
        guard line.count > 1 else { return 0 }
        return zip(line, line.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    /// Điểm cách cuối đường ít nhất `meters` về phía trước đó (hoặc điểm đầu).
    static func pointBackward(_ line: [CLLocationCoordinate2D], meters: Double) -> CLLocationCoordinate2D {
        var acc = 0.0
        var i = line.count - 1
        while i > 0 {
            acc += distance(line[i], line[i - 1])
            i -= 1
            if acc >= meters { break }
        }
        return line[i]
    }

    /// Điểm cách đầu đường ít nhất `meters` về phía sau (hoặc điểm cuối).
    static func pointForward(_ line: [CLLocationCoordinate2D], meters: Double) -> CLLocationCoordinate2D {
        var acc = 0.0
        var i = 0
        while i < line.count - 1 {
            acc += distance(line[i], line[i + 1])
            i += 1
            if acc >= meters { break }
        }
        return line[i]
    }

    static func isRoundabout(_ text: String) -> Bool {
        let t = text.lowercased()
        return t.contains("roundabout") || t.contains("traffic circle") || t.contains("vòng xuyến") || t.contains("vòng xoay")
    }

    static func isArrival(_ text: String) -> Bool {
        let t = text.lowercased()
        return t.contains("arrive") || t.contains("destination") || t.contains("đã đến") || t.contains("đến nơi")
    }

    /// Loại rẽ khi chuyển từ đoạn `incoming` sang đoạn `outgoing`, tính theo hình học.
    static func maneuver(incoming: [CLLocationCoordinate2D], outgoing: [CLLocationCoordinate2D], text: String) -> Maneuver {
        if isRoundabout(text) { return .roundabout }
        guard incoming.count > 1, outgoing.count > 1 else { return .straight }
        let bIn = bearing(pointBackward(incoming, meters: 25), incoming[incoming.count - 1])
        let bOut = bearing(outgoing[0], pointForward(outgoing, meters: 25))
        let d = normalize(bOut - bIn) // dương = rẽ phải
        let a = abs(d)
        if a < 25 { return .straight }
        if a < 65 { return d > 0 ? .slightRight : .slightLeft }
        if a < 115 { return d > 0 ? .right : .left }
        if a < 165 { return d > 0 ? .sharpRight : .sharpLeft }
        return .uTurn
    }

    /// Chiếu điểm lên đường, có thể xét `course` (chỉ nên bật khi tốc độ > 3 m/s
    /// và course hợp lệ) để không chọn nhầm làn/đoạn đường song song ngược chiều
    /// hoặc nhánh quay đầu.
    static func detailedProjection(
        _ p: CLLocationCoordinate2D,
        on line: [CLLocationCoordinate2D],
        course: Double? = nil,
        applyCourse: Bool = false
    ) -> Projection {
        guard let first = line.first else {
            return Projection(off: 0, remaining: 0, cost: 0, segmentIndex: 0, segmentBearing: nil, headingDifference: nil)
        }
        guard line.count > 1 else {
            let off = distance(p, first)
            return Projection(off: off, remaining: 0, cost: off, segmentIndex: 0, segmentBearing: nil, headingDifference: nil)
        }
        let lat0 = p.latitude * .pi / 180
        let kx = cos(lat0) * 111_320.0
        let ky = 110_574.0
        func xy(_ c: CLLocationCoordinate2D) -> (Double, Double) {
            ((c.longitude - p.longitude) * kx, (c.latitude - p.latitude) * ky)
        }
        let pts = line.map(xy)
        var segLen = [Double]()
        for i in 0..<(pts.count - 1) {
            segLen.append(hypot(pts[i + 1].0 - pts[i].0, pts[i + 1].1 - pts[i].1))
        }
        let validCourse: Double? = {
            guard applyCourse, let c = course, c.isFinite, c >= 0, c <= 360 else { return nil }
            return c
        }()
        var bestOff = Double.infinity
        var bestCost = Double.infinity
        var bestIndex = 0
        var bestT = 0.0
        var bestBearing: Double?
        var bestHeadingDiff: Double?
        for i in 0..<(pts.count - 1) {
            let (x1, y1) = pts[i], (x2, y2) = pts[i + 1]
            let dx = x2 - x1, dy = y2 - y1
            let len2 = dx * dx + dy * dy
            // Điểm p nằm ở gốc (0,0).
            let t = len2 > 0 ? max(0, min(1, (-x1 * dx - y1 * dy) / len2)) : 0
            let off = hypot(x1 + t * dx, y1 + t * dy)
            let segBearing = bearing(line[i], line[i + 1])
            var diff: Double?
            var cost = off
            if let c = validCourse {
                let d = abs(normalize(segBearing - c))
                diff = d
                cost += d / 2.0 // phạt theo độ lệch hướng, đơn vị ~mét
            }
            if cost < bestCost {
                bestCost = cost
                bestOff = off
                bestIndex = i
                bestT = t
                bestBearing = segBearing
                bestHeadingDiff = diff
            }
        }
        var remaining = (1 - bestT) * segLen[bestIndex]
        if bestIndex + 1 < segLen.count {
            remaining += segLen[(bestIndex + 1)...].reduce(0, +)
        }
        return Projection(
            off: bestOff,
            remaining: remaining,
            cost: bestCost,
            segmentIndex: bestIndex,
            segmentBearing: bestBearing,
            headingDifference: bestHeadingDiff
        )
    }

    /// Chiếu điểm lên đường. Trả về khoảng lệch (m) và quãng còn lại tới cuối đường (m).
    static func project(_ p: CLLocationCoordinate2D, on line: [CLLocationCoordinate2D]) -> (off: Double, remaining: Double) {
        let projection = detailedProjection(p, on: line)
        return (projection.off, projection.remaining)
    }

    static func format(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f km", meters / 1000).replacingOccurrences(of: ".", with: ",")
        }
        let rounded = meters >= 200 ? Int((meters / 50).rounded()) * 50 : Int((meters / 10).rounded()) * 10
        return "\(max(rounded, 10)) m"
    }
}
