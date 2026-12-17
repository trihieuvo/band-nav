import Foundation
import CoreLocation
import MapKit

@MainActor
final class NavigationEngine: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State { case idle, routing, navigating, arrived }

    // Tìm kiếm và lựa chọn
    @Published var query = ""
    @Published var results: [MKMapItem] = []
    @Published var destination: MKMapItem?
    @Published var transport: Transport = .motorbike
    @Published var simSpeed: Double = 15

    // Trạng thái dẫn đường
    @Published var state: State = .idle
    @Published var glyph = "–"
    @Published var distanceText = ""
    @Published var instruction = ""
    @Published var summary = ""
    @Published var log: [String] = []
    @Published var routeCoords: [CLLocationCoordinate2D] = []
    @Published var userCoord: CLLocationCoordinate2D?
    @Published var accuracy: Double?
    @Published var preciseLocation = true
    @Published var simulating = false
    private let keeper = BackgroundKeeper()

    weak var tester: NotificationTester?

    private let manager = CLLocationManager()
    private let router = MapKitRouter()
    private var lastLocation: CLLocation?
    private var pendingStart = false
    private var simulate = false
    private var route: NavRoute?
    private var legIndex = 0
    private var sent: Set<Double> = []
    private var lastSend = Date.distantPast
    private var offRouteCount = 0
    private var lastReroute = Date.distantPast
    private var simTask: Task<Void, Never>?

    private let minInterval: TimeInterval = 5
    private let arrivalRadius = 25.0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        manager.pausesLocationUpdatesAutomatically = false
    }

    // MARK: - Tìm điểm đến

    func prepare() {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }

    func search() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text
        if let l = lastLocation {
            request.region = MKCoordinateRegion(center: l.coordinate, latitudinalMeters: 30_000, longitudinalMeters: 30_000)
        }
        Task {
            do {
                let response = try await MKLocalSearch(request: request).start()
                results = response.mapItems
                add("Tìm \"\(text)\": \(results.count) kết quả")
            } catch {
                add("Tìm lỗi: \(error.localizedDescription)")
            }
        }
    }

    func selectCoordinate(_ c: CLLocationCoordinate2D) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: c))
        item.name = "Điểm đã chọn"
        destination = item
        results = []
        add("Chọn đích trên bản đồ")
        let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] marks, _ in
            guard let m = marks?.first else { return }
            let name = [m.name, m.thoroughfare, m.subLocality].compactMap { $0 }.first ?? "Điểm đã chọn"
            Task { @MainActor in
                guard let self, self.destination?.placemark.coordinate.latitude == c.latitude else { return }
                self.destination?.name = name
                self.objectWillChange.send()
            }
        }
    }

    func select(_ item: MKMapItem) {
        destination = item
        results = []
        add("Chọn đích: \(item.name ?? "không tên")")
    }

    // MARK: - Bắt đầu / dừng

    func start(simulate: Bool) {
        guard destination != nil else { add("Chưa chọn đích"); return }
        guard state != .routing else { return }
        stop(silent: true)
        self.simulate = simulate
        simulating = simulate
        state = .routing
        summary = "Đang tính tuyến…"
        pendingStart = true
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        if let l = lastLocation, Date().timeIntervalSince(l.timestamp) < 20 {
            handle(l)
        }
    }

    func stop(silent: Bool = false) {
        simTask?.cancel()
        simTask = nil
        pendingStart = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        route = nil
        routeCoords = []
        keeper.stop()
        simulating = false
        if state != .idle, !silent { add("Đã dừng dẫn đường") }
        state = .idle
        glyph = "–"
        distanceText = ""
        instruction = ""
    }

    private func beginRouting(from coordinate: CLLocationCoordinate2D, isReroute: Bool = false) async {
        guard let destination else { return }
        do {
            let r = try await router.route(from: coordinate, to: destination, transport: transport)
            guard !r.legs.isEmpty else { throw RouterError.noRoute }
            route = r
            routeCoords = r.coords
            keeper.start()
            legIndex = 0
            sent = []
            offRouteCount = 0
            state = .navigating
            let minutes = Int((r.expectedTravelTime / 60).rounded())
            summary = "\(Geo.format(r.distance)) · khoảng \(minutes) phút · \(r.legs.count) đoạn"
            add(isReroute ? "Đã tính lại tuyến: \(summary)" : "Tuyến: \(summary)")
            if !simulate { manager.allowsBackgroundLocationUpdates = true }
            if isReroute {
                notify(glyph: "○", title: "Tính lại tuyến", body: r.legs[0].endText)
            } else {
                notify(glyph: "↑", title: "Xuất phát", body: "\(summary)")
            }
            if simulate {
                manager.stopUpdatingLocation()
                startSimulation()
            }
        } catch {
            add("Tính tuyến lỗi: \(error.localizedDescription)")
            state = .idle
            summary = "Lỗi tính tuyến"
        }
    }

    // MARK: - Xử lý vị trí

    private func handle(_ location: CLLocation) {
        lastLocation = location
        if !(simulate && state == .navigating) {
            userCoord = location.coordinate
            accuracy = location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil
        }
        if pendingStart {
            pendingStart = false
            Task { await beginRouting(from: location.coordinate) }
            return
        }
        guard !simulate else { return }
        process(location.coordinate)
    }

    private func process(_ coordinate: CLLocationCoordinate2D) {
        guard state == .navigating, let route else { return }
        let last = route.legs.count - 1

        // Chọn đoạn hiện tại: chỉ đi tới, ưu tiên đoạn có chỉ số nhỏ nếu chênh lệch không đáng kể.
        var best = legIndex
        var bestOff = Double.infinity
        var bestRemaining = 0.0
        for j in legIndex...min(legIndex + 2, last) {
            let p = Geo.project(coordinate, on: route.legs[j].coords)
            if bestOff == .infinity || p.off < bestOff - 3 {
                best = j; bestOff = p.off; bestRemaining = p.remaining
            }
        }
        if best != legIndex {
            legIndex = best
            sent = []
            announceLongStraight()
        }

        // Lệch tuyến
        if bestOff > 60 {
            offRouteCount += 1
            if offRouteCount >= 3, Date().timeIntervalSince(lastReroute) > 20 {
                lastReroute = Date()
                add("Lệch tuyến \(Int(bestOff)) m, tính lại")
                let from = coordinate
                Task { await beginRouting(from: from, isReroute: true) }
                return
            }
        } else {
            offRouteCount = 0
        }

        let leg = route.legs[legIndex]
        glyph = leg.endManeuver.glyph
        distanceText = Geo.format(bestRemaining)
        instruction = leg.endText

        // Đến nơi
        if legIndex == last, bestRemaining <= arrivalRadius {
            notify(glyph: "★", title: "Đã đến nơi", body: destination?.name ?? "", force: true)
            state = .arrived
            simTask?.cancel()
            manager.stopUpdatingLocation()
            manager.allowsBackgroundLocationUpdates = false
            add("Đã đến nơi")
            return
        }

        // Mốc khoảng cách: chọn mốc gần nhất đã tới, đánh dấu mọi mốc xa hơn là đã gửi.
        let due = transport.milestones.filter { bestRemaining <= $0 && !sent.contains($0) }
        if let nearest = due.min() {
            let label = leg.endManeuver == .uTurn ? "Quay đầu " : ""
            let title = "\(leg.endManeuver.glyph) \(label)\(Geo.format(bestRemaining))"
            if notify(glyph: nil, title: title, body: leg.endText) {
                due.forEach { sent.insert($0) }
            }
        }
    }

    private func announceLongStraight() {
        guard let route, legIndex < route.legs.count else { return }
        let leg = route.legs[legIndex]
        guard leg.distance > 1500 else { return }
        notify(glyph: nil, title: "↑ Thẳng \(Geo.format(leg.distance))", body: leg.endText)
    }

    // MARK: - Thông báo

    /// Gửi thông báo, tôn trọng khoảng chờ tối thiểu. Trả về true nếu đã gửi.
    @discardableResult
    private func notify(glyph: String?, title: String, body: String, force: Bool = false) -> Bool {
        if !force, Date().timeIntervalSince(lastSend) < minInterval { return false }
        lastSend = Date()
        let full = glyph.map { "\($0) \(title)" } ?? title
        tester?.send(title: full, body: body, identifier: UUID().uuidString)
        add("Gửi: \(full) | \(body)")
        return true
    }

    // MARK: - Mô phỏng

    private func startSimulation() {
        simTask?.cancel()
        guard let route, route.coords.count > 1 else { return }
        let points = route.coords
        simTask = Task { [weak self] in
            var index = 0
            var position = points[0]
            while !Task.isCancelled, index < points.count - 1 {
                guard let self else { return }
                var move = self.simSpeed
                while move > 0, index < points.count - 1 {
                    let d = Geo.distance(position, points[index + 1])
                    if d <= move {
                        move -= d
                        position = points[index + 1]
                        index += 1
                    } else {
                        let f = move / d
                        position = CLLocationCoordinate2D(
                            latitude: position.latitude + (points[index + 1].latitude - position.latitude) * f,
                            longitude: position.longitude + (points[index + 1].longitude - position.longitude) * f
                        )
                        move = 0
                    }
                }
                self.userCoord = position
                self.accuracy = nil
                self.process(position)
                if self.state != .navigating { return }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    // MARK: - Nhật ký

    func add(_ line: String) {
        let time = Date().formatted(date: .omitted, time: .standard)
        log.insert("[\(time)] \(line)", at: 0)
        if log.count > 150 { log.removeLast() }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in self.handle(last) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let precise = manager.accuracyAuthorization == .fullAccuracy
        Task { @MainActor in
            self.preciseLocation = precise
            if !precise { self.add("Vị trí đang ở chế độ gần đúng: bật \"Vị trí chính xác\" trong Cài đặt") }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in self.add("Vị trí lỗi: \(message)") }
    }
}
