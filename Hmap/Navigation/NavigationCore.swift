import Foundation
import CoreLocation
import MapKit

/// Kết quả chọn đoạn tuyến hiện tại.
struct LegMatch: Equatable {
    let index: Int
    let off: Double
    let remaining: Double
    let headingDifference: Double?
}

/// Một mốc báo sắp tới ngã rẽ.
struct MilestoneBucket: Equatable {
    let stage: Int
    let distance: Double
    let timeToTurn: TimeInterval?
    let isFinal: Bool
}

/// Quyết định gửi một thông báo mốc.
struct MilestoneDecision: Equatable {
    let stage: Int
    let distance: Double
    let isFinal: Bool
    /// Các mốc đã bị "tiêu thụ" khi gửi thông báo này (tránh nuốt mốc xa hơn khi đã đi qua).
    let stages: Set<Int>
}

/// Trạng thái các mốc đã báo trong một đoạn (một ngã rẽ).
struct MilestoneState: Equatable {
    var legIndex: Int
    var sentStages: Set<Int>
    var announcements: Int

    init(legIndex: Int = 0) {
        self.legIndex = legIndex
        self.sentStages = []
        self.announcements = 0
    }
}

/// Logic thuần, không phụ thuộc UI/đồng hồ, để test bằng XCTest.
enum NavigationCore {
    static let routeArrivalRadius = 25.0
    static let badAccuracyLimit = 65.0
    static let minInterval: TimeInterval = 5
    static let maxAnnouncementsPerLeg = 3
    static let courseSpeedThreshold = 3.0
    static let rerouteOffThreshold = 60.0
    static let rerouteRetryInterval: TimeInterval = 20
    static let routingTimeout: TimeInterval = 20
    static let thenThreshold = 150.0
    static let sampleNotificationLengths = [15, 25, 35, 50]
    static let sampleSpacing: TimeInterval = 3

    static let notificationPermissionMessage = "Quyền thông báo bị tắt. Mở Cài đặt › Hmap › Thông báo để band nhận chỉ dẫn."
    static let networkErrorMessage = "Không có kết nối mạng. Kiểm tra Wi-Fi/4G rồi thử lại."
    static let noRouteErrorMessage = "Không tìm được tuyến đường phù hợp."

    // MARK: - Chọn đoạn tuyến (xét course)

    static func shouldUseCourse(course: Double?, speed: Double) -> Bool {
        guard speed > courseSpeedThreshold, let c = course, c.isFinite, c >= 0, c <= 360 else { return false }
        return true
    }

    /// Chọn đoạn gần nhất trong [currentIndex, currentIndex + 2].
    /// Chỉ dùng `course` khi tốc độ > 3 m/s và course hợp lệ (feature 18).
    static func selectLeg(
        coordinate: CLLocationCoordinate2D,
        course: Double?,
        speed: Double,
        legs: [[CLLocationCoordinate2D]],
        currentIndex: Int
    ) -> LegMatch? {
        guard !legs.isEmpty else { return nil }
        let start = max(0, min(currentIndex, legs.count - 1))
        let end = min(start + 2, legs.count - 1)
        let useCourse = shouldUseCourse(course: course, speed: speed)
        var best: LegMatch?
        var bestCost = Double.infinity
        for j in start...end {
            let projection = Geo.detailedProjection(
                coordinate,
                on: legs[j],
                course: useCourse ? course : nil,
                applyCourse: useCourse
            )
            if best == nil || projection.cost < bestCost - 3 {
                bestCost = projection.cost
                best = LegMatch(
                    index: j,
                    off: projection.off,
                    remaining: projection.remaining,
                    headingDifference: projection.headingDifference
                )
            }
        }
        return best
    }

    // MARK: - Mốc báo

    /// Danh sách mốc cho ngã rẽ hiện tại. Chế độ theo tốc độ dùng thời gian tới chỗ rẽ
    /// với sàn khoảng cách; chế độ cố định dùng `Transport.milestones`.
    static func milestones(transport: Transport, speed: Double, speedBased: Bool) -> [MilestoneBucket] {
        if !speedBased {
            let distances = Array(transport.milestones.prefix(maxAnnouncementsPerLeg))
            return distances.enumerated().map { index, distance in
                MilestoneBucket(
                    stage: index,
                    distance: distance,
                    timeToTurn: nil,
                    isFinal: index == distances.count - 1
                )
            }
        }
        let safeSpeed = (speed.isFinite && speed > 0) ? speed : 0
        let thresholds: [TimeInterval]
        let floors: [Double]
        switch transport {
        case .walking:
            thresholds = [15, 8, 3]
            floors = [60, 25, 10]
        case .motorbike, .car:
            thresholds = [20, 10, 4]
            floors = [150, 80, 30]
        }
        return (0..<maxAnnouncementsPerLeg).map { stage in
            let raw = safeSpeed * thresholds[stage]
            return MilestoneBucket(
                stage: stage,
                distance: max(raw, floors[stage]),
                timeToTurn: thresholds[stage],
                isFinal: stage == maxAnnouncementsPerLeg - 1
            )
        }
    }

    /// Xem có mốc nào tới hạn chưa mà không thay đổi trạng thái.
    static func nextMilestone(
        state: MilestoneState,
        legIndex: Int,
        remaining: Double,
        transport: Transport,
        speed: Double,
        speedBased: Bool
    ) -> MilestoneDecision? {
        let fresh = state.legIndex == legIndex ? state : MilestoneState(legIndex: legIndex)
        guard fresh.announcements < maxAnnouncementsPerLeg else { return nil }
        let buckets = milestones(transport: transport, speed: speed, speedBased: speedBased)
        guard !buckets.isEmpty else { return nil }
        let due = buckets.filter { remaining <= $0.distance && !fresh.sentStages.contains($0.stage) }
        guard !due.isEmpty else { return nil }
        let chosen = due.sorted { a, b in
            if a.distance == b.distance { return a.stage > b.stage }
            return a.distance < b.distance
        }.first!
        let finalStage = buckets.last?.stage ?? (maxAnnouncementsPerLeg - 1)
        return MilestoneDecision(
            stage: chosen.stage,
            distance: chosen.distance,
            isFinal: chosen.stage == finalStage,
            stages: Set(due.map(\.stage))
        )
    }

    static func markMilestone(_ decision: MilestoneDecision, state: inout MilestoneState, legIndex: Int) {
        if state.legIndex != legIndex {
            state = MilestoneState(legIndex: legIndex)
        }
        state.sentStages.formUnion(decision.stages)
        state.announcements += 1
    }

    // MARK: - "Sau đó"

    static func thenInstruction(distanceBetween: Double, nextManeuver: Maneuver, nextText: String) -> String {
        guard distanceBetween >= 0, distanceBetween < thenThreshold else { return "" }
        return RouteFormatter.thenLine(maneuver: nextManeuver, text: nextText)
    }

    // MARK: - Đo lường

    static func remainingTime(expected: TimeInterval, totalDistance: Double, remaining: Double) -> TimeInterval {
        guard expected > 0, totalDistance > 0, remaining > 0 else { return 0 }
        return expected * min(1, remaining / totalDistance)
    }

    static func isAcceptableAccuracy(_ horizontalAccuracy: Double, limit: Double = badAccuracyLimit) -> Bool {
        horizontalAccuracy >= 0 && horizontalAccuracy <= limit
    }

    /// Tốc độ suy ra khi mẫu GPS không có `speed` (< 0).
    /// `dt >= 10` giây thì coi như đứng yên (0), tránh giữ tốc độ cũ.
    static func fallbackSpeed(
        distanceFromPrevious: Double,
        dt: TimeInterval,
        currentSpeed: Double
    ) -> Double {
        guard dt > 0.2 else { return currentSpeed }
        if dt < 10 {
            let calculated = distanceFromPrevious / dt
            return calculated.isFinite && calculated >= 0 ? calculated : currentSpeed
        }
        return 0
    }

    // MARK: - Thông báo lỗi tiếng Việt

    static func routeErrorMessage(_ error: Error) -> String {
        if let routerError = error as? RouterError {
            switch routerError {
            case .noRoute:
                return noRouteErrorMessage
            }
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut,
                 .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
                 .internationalRoamingOff, .dataNotAllowed, .callIsActive:
                return networkErrorMessage
            default:
                break
            }
        }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            return networkErrorMessage
        }
        if ns.domain == "MKErrorDomain", let raw = UInt(exactly: ns.code), let code = MKError.Code(rawValue: raw) {
            switch code {
            case .directionsNotFound:
                return noRouteErrorMessage
            case .serverFailure, .loadingThrottled:
                return "Không kết nối được máy chủ bản đồ. Kiểm tra mạng rồi thử lại."
            case .placemarkNotFound:
                return "Không tìm thấy điểm đến."
            case .decodingFailed:
                return "Lỗi dữ liệu tuyến đường. Thử lại sau."
            default:
                break
            }
        }
        if error is CancellationError {
            return "Đã huỷ tính tuyến."
        }
        return "Không tính được tuyến đường: \(error.localizedDescription)"
    }

    static func locationPermissionMessage(for status: CLAuthorizationStatus) -> String {
        switch status {
        case .denied:
            return "Quyền vị trí bị từ chối. Mở Cài đặt › Hmap › Vị trí để bật."
        case .restricted:
            return "Vị trí bị hạn chế trên thiết bị này."
        case .notDetermined:
            return "Chưa cấp quyền vị trí. Hãy đồng ý để dùng định vị."
        case .authorizedAlways, .authorizedWhenInUse:
            return ""
        @unknown default:
            return "Không xác định được quyền vị trí."
        }
    }

    static func locationErrorMessage(_ error: Error) -> String {
        if let clError = error as? CLError {
            switch clError.code {
            case .denied:
                return locationPermissionMessage(for: .denied)
            case .locationUnknown:
                return "Chưa xác định được vị trí. Thử lại ở nơi thoáng hơn."
            case .network:
                return "Lỗi định vị do kết nối mạng."
            default:
                break
            }
        }
        return "Lỗi vị trí: \(error.localizedDescription)"
    }

    // MARK: - Mẫu kiểm tra độ dài (feature 17)

    /// Mốc thời gian gửi mẫu: cách nhau `sampleSpacing` giây, tính từ `baseDelay`.
    static func sampleDelays(baseDelay: TimeInterval, count: Int) -> [TimeInterval] {
        guard count > 0 else { return [] }
        let base = max(0, baseDelay)
        return (0..<count).map { base + Double($0) * sampleSpacing }
    }

    /// Chuỗi dài đúng `length` ký tự, có dấu tiếng Việt và đánh số vị trí mỗi 5 ký tự.
    static func sampleNotificationText(length: Int, variant: Int) -> String {
        guard length > 0 else { return "" }
        let base = Array("Đường Nguyễn Huệ, phố Hà Nội, Việt Nam, quận Ba Đình, cầu Sông Hồng")
        guard !base.isEmpty else { return String(repeating: "A", count: length) }
        let offset = (abs(variant) * 7) % base.count
        var chars: [Character] = []
        chars.reserveCapacity(length)
        for i in 0..<length {
            if i > 0 && i % 5 == 0 {
                let marker = ((i / 5 - 1) % 9) + 1
                chars.append(String(marker).first ?? "1")
            } else {
                chars.append(base[(i + offset) % base.count])
            }
        }
        return String(chars)
    }
}
