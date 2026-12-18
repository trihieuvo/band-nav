import XCTest
import CoreLocation
@testable import Hmap

final class RouteFormatterTests: XCTestCase {
    func testTurnTitlesUseBandGlyphs() {
        XCTAssertEqual(RouteFormatter.turnTitle(maneuver: .left, distance: 80), "← 80 m")
        XCTAssertEqual(RouteFormatter.turnTitle(maneuver: .right, distance: 200), "→ 200 m")
        XCTAssertEqual(RouteFormatter.turnTitle(maneuver: .uTurn, distance: 80), "↓ Quay đầu 80 m")
        XCTAssertEqual(RouteFormatter.turnTitle(maneuver: .roundabout, distance: 120), "◎ 120 m")
        XCTAssertEqual(RouteFormatter.turnTitle(maneuver: .arrive, distance: 300), "★ 300 m")
    }

    func testAsciiTextReplacesMapKitPunctuation() {
        XCTAssertEqual(RouteFormatter.asciiText("A – B — C • D … E"), "A - B - C - D ... E")
        let body = RouteFormatter.notificationBody(instruction: "Rẽ phải vào Đường A–B", then: "")
        XCTAssertFalse(body.contains("–"))
        let speech = RouteFormatter.speechText(maneuver: .right, distance: 80, instruction: "Rẽ phải vào Đường A—B")
        XCTAssertFalse(speech.contains("—"))
        XCTAssertTrue(speech.contains("A-B"))
    }

    func testAbbreviateStreet() {
        XCTAssertEqual(RouteFormatter.abbreviateStreet("Rẽ phải vào Đường Nguyễn Huệ"), "Rẽ phải vào Đ. Nguyễn Huệ")
        XCTAssertEqual(RouteFormatter.abbreviateStreet("Đại lộ Lê Lợi"), "ĐL. Lê Lợi")
        XCTAssertEqual(RouteFormatter.abbreviateStreet("Quốc lộ 1A"), "QL. 1A")
        XCTAssertEqual(RouteFormatter.abbreviateStreet("đường Trần Phú"), "Đ. Trần Phú")
        XCTAssertEqual(RouteFormatter.abbreviateStreet("Phố Hàng Bài"), "P. Hàng Bài")
        XCTAssertEqual(RouteFormatter.abbreviateStreet(""), "")
    }

    func testThenLineAndNotificationBody() {
        let then = RouteFormatter.thenLine(maneuver: .left, text: "Rẽ trái vào Đường Lê Lợi")
        XCTAssertEqual(then, "Sau đó: ← Rẽ trái vào Đ. Lê Lợi")
        let body = RouteFormatter.notificationBody(instruction: "Rẽ phải vào Đường Nguyễn Huệ", then: then)
        XCTAssertEqual(body, "Rẽ phải vào Đ. Nguyễn Huệ\nSau đó: ← Rẽ trái vào Đ. Lê Lợi")
        XCTAssertEqual(RouteFormatter.notificationBody(instruction: "", then: then), then)
        XCTAssertEqual(RouteFormatter.notificationBody(instruction: "Rẽ phải", then: ""), "Rẽ phải")
    }

    func testNotificationSummaryHasNoUnsupportedMiddleDot() {
        let safe = RouteFormatter.notificationSummary(distance: 1500, expectedTravelTime: 300, hasHighways: true)
        XCTAssertFalse(safe.contains("·"))
        XCTAssertTrue(safe.contains("cao tốc"))
        XCTAssertTrue(safe.contains("1,5 km"))
    }

    func testDurationFormatting() {
        XCTAssertEqual(RouteFormatter.formatDuration(0), "0 phút")
        XCTAssertEqual(RouteFormatter.formatDuration(30), "< 1 phút")
        XCTAssertEqual(RouteFormatter.formatDuration(60), "1 phút")
        XCTAssertEqual(RouteFormatter.formatDuration(3599), "59 phút")
        XCTAssertEqual(RouteFormatter.formatDuration(3600), "1 giờ")
        XCTAssertEqual(RouteFormatter.formatDuration(3900), "1 giờ 5 phút")
    }

    func testSpeechText() {
        XCTAssertEqual(RouteFormatter.spokenDistance(80), "80 mét")
        XCTAssertEqual(RouteFormatter.spokenDistance(1500), "1,5 ki-lô-mét")
        XCTAssertEqual(
            RouteFormatter.speechText(maneuver: .arrive, distance: 300, instruction: "Đến nơi"),
            "Còn 300 mét nữa đến nơi."
        )
        let speech = RouteFormatter.speechText(maneuver: .right, distance: 80, instruction: "Rẽ phải vào Đường Nguyễn Huệ")
        XCTAssertTrue(speech.contains("Rẽ phải sau 80 mét"))
        let uturn = RouteFormatter.speechText(maneuver: .uTurn, distance: 80, instruction: "Quay đầu")
        XCTAssertTrue(uturn.contains("Quay đầu sau 80 mét"))
    }

    func testGeoProjectionAndFormatting() {
        let a = CLLocationCoordinate2D(latitude: 10.0000, longitude: 106.0000)
        let b = CLLocationCoordinate2D(latitude: 10.0010, longitude: 106.0000)
        let mid = CLLocationCoordinate2D(latitude: 10.0005, longitude: 106.0000)
        let projected = Geo.project(mid, on: [a, b])
        XCTAssertLessThan(projected.off, 1.0)
        XCTAssertGreaterThan(projected.remaining, 50)
        XCTAssertLessThan(projected.remaining, 60)
        XCTAssertEqual(Geo.normalize(190), -170, accuracy: 0.001)
        XCTAssertEqual(Geo.format(100), "100 m")
        XCTAssertEqual(Geo.format(1500), "1,5 km")
        XCTAssertEqual(Geo.maneuver(incoming: [a, b], outgoing: [b, b], text: "rẽ phải"), .straight)
    }
}
