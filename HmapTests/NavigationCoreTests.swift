import XCTest
import CoreLocation
@testable import Hmap

final class NavigationCoreTests: XCTestCase {
    // MARK: - Feature 18: chọn đoạn có xét course

    func testShouldUseCourseOnlyWhenFastAndValid() {
        XCTAssertFalse(NavigationCore.shouldUseCourse(course: 90, speed: 2.9))
        XCTAssertTrue(NavigationCore.shouldUseCourse(course: 90, speed: 3.1))
        XCTAssertTrue(NavigationCore.shouldUseCourse(course: 90, speed: 10))
        XCTAssertFalse(NavigationCore.shouldUseCourse(course: -1, speed: 10))
        XCTAssertFalse(NavigationCore.shouldUseCourse(course: nil, speed: 10))
        XCTAssertFalse(NavigationCore.shouldUseCourse(course: 400, speed: 10))
    }

    func testDetailedProjectionUsesCourseToPickOppositeDirectionSegment() {
        // Đi lên phía bắc rồi quay đầu đi xuống trên làn bên cạnh.
        let line: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 10.0000, longitude: 106.00000),
            CLLocationCoordinate2D(latitude: 10.0010, longitude: 106.00000),
            CLLocationCoordinate2D(latitude: 10.0010, longitude: 106.00002),
            CLLocationCoordinate2D(latitude: 10.0000, longitude: 106.00002)
        ]
        let p = CLLocationCoordinate2D(latitude: 10.0005, longitude: 106.00001)
        let north = Geo.detailedProjection(p, on: line, course: 0, applyCourse: true)
        XCTAssertEqual(north.segmentIndex, 0)
        XCTAssertLessThan(north.headingDifference ?? 999, 10)
        XCTAssertGreaterThanOrEqual(north.off, 0)
        let south = Geo.detailedProjection(p, on: line, course: 180, applyCourse: true)
        XCTAssertEqual(south.segmentIndex, 2)
        XCTAssertLessThan(south.headingDifference ?? 999, 10)
        XCTAssertGreaterThan(south.cost, 0)
    }

    func testSelectLegWithCourseReturnsMatch() {
        let line: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 10.0000, longitude: 106.00000),
            CLLocationCoordinate2D(latitude: 10.0010, longitude: 106.00000),
            CLLocationCoordinate2D(latitude: 10.0010, longitude: 106.00002),
            CLLocationCoordinate2D(latitude: 10.0000, longitude: 106.00002)
        ]
        let p = CLLocationCoordinate2D(latitude: 10.0005, longitude: 106.00001)
        let match = NavigationCore.selectLeg(
            coordinate: p,
            course: 180,
            speed: 10,
            legs: [line],
            currentIndex: 0
        )
        XCTAssertEqual(match?.index, 0)
        XCTAssertNotNil(match)
        XCTAssertLessThan(match?.headingDifference ?? 999, 10)
    }

    // MARK: - Feature 10: mốc báo theo tốc độ

    func testSpeedBasedMilestonesUseTimeAndDistanceFloor() {
        let fast = NavigationCore.milestones(transport: .motorbike, speed: 10, speedBased: true)
        XCTAssertEqual(fast.count, 3)
        XCTAssertEqual(fast[0].distance, 200, accuracy: 0.001) // 10 m/s * 20s
        XCTAssertEqual(fast[1].distance, 100, accuracy: 0.001) // 10 m/s * 10s
        XCTAssertEqual(fast[2].distance, 40, accuracy: 0.001)  // 10 m/s * 4s
        XCTAssertTrue(fast[2].isFinal)
        XCTAssertFalse(fast[0].isFinal)

        let slow = NavigationCore.milestones(transport: .motorbike, speed: 0.5, speedBased: true)
        XCTAssertEqual(slow.map(\.distance), [150, 80, 30]) // sàn khoảng cách

        let walking = NavigationCore.milestones(transport: .walking, speed: 1, speedBased: true)
        XCTAssertEqual(walking.map(\.distance), [60, 25, 10])
    }

    func testFixedMilestonesFallback() {
        let fixed = NavigationCore.milestones(transport: .car, speed: 30, speedBased: false)
        XCTAssertEqual(fixed.map(\.distance), [500, 200, 30])
        XCTAssertEqual(fixed.count, 3)
        XCTAssertTrue(fixed.last?.isFinal ?? false)
    }

    func testMilestonesTriggerOnceMaxThreeAndFinalFlag() {
        var state = MilestoneState(legIndex: 0)
        let t = Transport.motorbike
        XCTAssertNil(NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 250, transport: t, speed: 10, speedBased: true))

        guard let first = NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 190, transport: t, speed: 10, speedBased: true) else {
            return XCTFail("Thiếu mốc đầu")
        }
        XCTAssertEqual(first.stage, 0)
        XCTAssertFalse(first.isFinal)
        NavigationCore.markMilestone(first, state: &state, legIndex: 0)
        XCTAssertNil(NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 190, transport: t, speed: 10, speedBased: true))

        guard let second = NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 95, transport: t, speed: 10, speedBased: true) else {
            return XCTFail("Thiếu mốc giữa")
        }
        XCTAssertEqual(second.stage, 1)
        XCTAssertFalse(second.isFinal)
        NavigationCore.markMilestone(second, state: &state, legIndex: 0)

        guard let final = NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 35, transport: t, speed: 10, speedBased: true) else {
            return XCTFail("Thiếu mốc cuối")
        }
        XCTAssertEqual(final.stage, 2)
        XCTAssertTrue(final.isFinal)
        NavigationCore.markMilestone(final, state: &state, legIndex: 0)
        XCTAssertEqual(state.announcements, 3)

        // Đứng yên / cùng khoảng cách: không lặp.
        XCTAssertNil(NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 35, transport: t, speed: 10, speedBased: true))
        XCTAssertNil(NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 10, transport: t, speed: 10, speedBased: true))
    }

    func testMilestoneJumpMarksAllPassedStages() {
        var state = MilestoneState(legIndex: 0)
        guard let jumped = NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 20, transport: .motorbike, speed: 10, speedBased: true) else {
            return XCTFail("Thiếu mốc")
        }
        XCTAssertEqual(jumped.stage, 2)
        XCTAssertTrue(jumped.isFinal)
        XCTAssertEqual(jumped.stages, Set([0, 1, 2]))
        NavigationCore.markMilestone(jumped, state: &state, legIndex: 0)
        XCTAssertNil(NavigationCore.nextMilestone(state: state, legIndex: 0, remaining: 5, transport: .motorbike, speed: 10, speedBased: true))
    }

    func testNewLegResetsMilestoneState() {
        var state = MilestoneState(legIndex: 0)
        state.sentStages = [0, 1, 2]
        state.announcements = 3
        let next = NavigationCore.nextMilestone(state: state, legIndex: 1, remaining: 150, transport: .motorbike, speed: 10, speedBased: true)
        XCTAssertNotNil(next)
        XCTAssertEqual(next?.stage, 0)
    }

    // MARK: - Feature 16, 9, 17, 4

    func testThenInstructionThreshold() {
        XCTAssertEqual(
            NavigationCore.thenInstruction(distanceBetween: 150, nextManeuver: .left, nextText: "Rẽ trái"),
            ""
        )
        XCTAssertTrue(
            NavigationCore.thenInstruction(distanceBetween: 149, nextManeuver: .left, nextText: "Rẽ trái vào Đường Lê Lợi")
                .hasPrefix("Sau đó: ←")
        )
        XCTAssertTrue(
            NavigationCore.thenInstruction(distanceBetween: 100, nextManeuver: .right, nextText: "Rẽ phải")
                .hasPrefix("Sau đó: →")
        )
    }

    func testRemainingTimeScalesWithDistance() {
        XCTAssertEqual(NavigationCore.remainingTime(expected: 600, totalDistance: 1000, remaining: 500), 300, accuracy: 0.001)
        XCTAssertEqual(NavigationCore.remainingTime(expected: 600, totalDistance: 1000, remaining: 0), 0, accuracy: 0.001)
        XCTAssertEqual(NavigationCore.remainingTime(expected: 600, totalDistance: 1000, remaining: 2000), 600, accuracy: 0.001)
    }

    func testSampleNotificationTextLengthsAndVietnamese() {
        for length in NavigationCore.sampleNotificationLengths {
            for variant in 0..<2 {
                let text = NavigationCore.sampleNotificationText(length: length, variant: variant)
                XCTAssertEqual(text.count, length)
                XCTAssertTrue(text.contains(where: { $0.isNumber }))
                XCTAssertTrue(text.unicodeScalars.contains(where: { $0.value > 0x7F }))
            }
        }
        XCTAssertEqual(Set(NavigationCore.sampleNotificationLengths), Set([15, 25, 35, 50]))
        XCTAssertEqual(NavigationCore.sampleNotificationText(length: 15, variant: 0),
                       NavigationCore.sampleNotificationText(length: 15, variant: 0))
    }

    func testErrorMessages() {
        XCTAssertTrue(NavigationCore.routeErrorMessage(RouterError.noRoute).contains("tuyến"))
        XCTAssertTrue(NavigationCore.routeErrorMessage(URLError(.notConnectedToInternet)).contains("mạng"))
        XCTAssertTrue(NavigationCore.locationPermissionMessage(for: .denied).contains("vị trí"))
        XCTAssertTrue(NavigationCore.notificationPermissionMessage.contains("thông báo"))
        XCTAssertTrue(NavigationCore.isAcceptableAccuracy(65))
        XCTAssertFalse(NavigationCore.isAcceptableAccuracy(65.01))
        XCTAssertFalse(NavigationCore.isAcceptableAccuracy(-1))
    }

    // MARK: - Tốc độ mẫu thiếu speed, giãn cách mẫu, quy tắc bước kế, glyphs

    func testFallbackSpeedUsesDistanceThenZeroAfterTenSeconds() {
        XCTAssertEqual(
            NavigationCore.fallbackSpeed(distanceFromPrevious: 30, dt: 5, currentSpeed: 8),
            6,
            accuracy: 0.001
        )
        XCTAssertEqual(
            NavigationCore.fallbackSpeed(distanceFromPrevious: 30, dt: 10, currentSpeed: 8),
            0
        )
        XCTAssertEqual(
            NavigationCore.fallbackSpeed(distanceFromPrevious: 300, dt: 30, currentSpeed: 8),
            0
        )
        XCTAssertEqual(
            NavigationCore.fallbackSpeed(distanceFromPrevious: 30, dt: 0.1, currentSpeed: 8),
            8
        )
    }

    func testSampleDelaysSpacedThreeSeconds() {
        XCTAssertEqual(NavigationCore.sampleDelays(baseDelay: 0, count: 4), [0.0, 3.0, 6.0, 9.0])
        XCTAssertEqual(NavigationCore.sampleDelays(baseDelay: 10, count: 4), [10.0, 13.0, 16.0, 19.0])
        XCTAssertEqual(NavigationCore.sampleDelays(baseDelay: 0, count: 0), [])
    }

    func testRouteStepPolicyOnlyDropsFinalOrVeryShortNextArrival() {
        XCTAssertTrue(RouteStepPolicy.treatsNextAsArrival(isFinalStep: true, nextLength: 200))
        XCTAssertTrue(RouteStepPolicy.treatsNextAsArrival(isFinalStep: false, nextLength: 5))
        XCTAssertFalse(
            RouteStepPolicy.treatsNextAsArrival(
                isFinalStep: false,
                nextLength: RouteStepPolicy.veryShortStepLength
            )
        )
        XCTAssertFalse(RouteStepPolicy.treatsNextAsArrival(isFinalStep: false, nextLength: 100))
    }

    func testGlyphsMatchBandDocs() {
        let confirmed = Set(Glyphs.confirmed.map(\.symbol))
        for symbol in ["←", "→", "↑", "↓", "↖", "↗", "↘", "↙", "↔", "⇒", "◎", "★"] {
            XCTAssertTrue(confirmed.contains(symbol), "Thiếu glyph đã xác nhận \(symbol)")
        }
        let candidates = Set(Glyphs.candidates.map(\.symbol))
        XCTAssertTrue(candidates.contains("↕"))
        let failed = Set(Glyphs.failed.map(\.symbol))
        for symbol in ["⇐", "⇑", "⇓", "⟵", "⟶", "↺", "↻", "➜", "➔", "⤴", "⤵", "✓"] {
            XCTAssertTrue(failed.contains(symbol), "Thiếu glyph lỗi \(symbol)")
            XCTAssertFalse(confirmed.contains(symbol))
            XCTAssertFalse(candidates.contains(symbol))
        }
        let all = Set(Glyphs.all.map(\.symbol))
        XCTAssertTrue(all.isDisjoint(with: failed))
    }
}
