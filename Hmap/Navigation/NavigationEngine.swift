import Foundation
import CoreLocation
import MapKit
import Combine
import UIKit

/// Lõi dẫn đường. API công khai cho UI:
/// - Trạng thái: `state` (`idle → routing → preview → navigating → arrived`), `errorMessage`, `warningMessage`.
/// - Tìm đích: `destination`, `selectCoordinate(_:)`, `select(_:)`, `selectPlace(_:)`.
/// - Xem trước tuyến: `previewRoutes`, `selectedRouteIndex`, `selectedPreviewRoute`, `hasHighways`,
///   `selectPreviewRoute(_:)`, `startNavigation()`.
/// - Bắt đầu/dừng/tiếp tục: `start(simulate:)`, `stop(silent:)`, `resumableTrip`,
///   `refreshResumableTrip()`, `resumeResumableTrip(simulate:)`, `discardResumableTrip()`.
/// - Đang đi: `glyph`, `distanceText`, `instruction`, `thenInstruction` ("Sau đó: ← …"),
///   `remainingDistance`, `remainingTime`, `eta` và các chuỗi định dạng sẵn
///   `remainingDistanceText`, `remainingTimeText`, `etaText`.
/// - Bản đồ: `routeCoords`, `userCoord`, `accuracy`, `preciseLocation`, `simulating`, `simSpeed`.
///
/// Lưu ý thay đổi so với bản cũ: `start(simulate:)` nay đưa vào `.preview`; UI cần gọi
/// `selectPreviewRoute(_:)` (nếu muốn) rồi `startNavigation()` để vào `.navigating`.
@MainActor
final class NavigationEngine: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State: Equatable { case idle, routing, preview, navigating, arrived }

    // MARK: - Tìm kiếm và lựa chọn

    @Published private(set) var destination: MKMapItem?
    @Published private(set) var selectedPlace: SavedPlace?
    @Published var transport: Transport = .motorbike {
        didSet {
            guard oldValue != transport else { return }
            guard state == .idle || state == .arrived else {
                transport = oldValue
                add("Không đổi phương tiện khi đang dẫn đường")
                return
            }
            if state == .arrived { stop(silent: true) }
        }
    }
    @Published var simSpeed: Double = 15

    // MARK: - Trạng thái dẫn đường

    @Published private(set) var state: State = .idle
    @Published var glyph = "–"
    @Published var distanceText = ""
    @Published var instruction = ""
    /// Dòng "Sau đó: ← …" khi lần rẽ kế tiếp cách ngã rẽ hiện tại dưới 150 m.
    @Published var thenInstruction = ""
    @Published var summary = ""
    @Published var errorMessage: String?
    @Published var warningMessage: String?
    @Published var routeCoords: [CLLocationCoordinate2D] = []
    /// Danh sách tuyến để xem trước và chọn.
    @Published private(set) var previewRoutes: [NavRoute] = []
    @Published private(set) var selectedRouteIndex = 0
    /// Tuyến đang chọn/đang đi có đoạn cao tốc hay không.
    @Published private(set) var hasHighways = false
    @Published var remainingDistance: Double = 0
    @Published var remainingTime: TimeInterval = 0
    @Published var eta: Date?
    @Published var log: [String] = []
    @Published var userCoord: CLLocationCoordinate2D?
    @Published var accuracy: Double?
    @Published var preciseLocation = true
    @Published var simulating = false
    /// Chuyến dở còn hiệu lực (< 6 giờ) để hỏi người dùng có tiếp tục không.
    @Published private(set) var resumableTrip: PendingTrip?

    let keeper = BackgroundKeeper.shared

    weak var tester: NotificationTester? {
        didSet {
            tester?.onPermissionDenied = { [weak self] in
                guard let self, AppSettings.bandEnabled else { return }
                self.errorMessage = NavigationCore.notificationPermissionMessage
                self.add(NavigationCore.notificationPermissionMessage)
            }
        }
    }

    private let manager = CLLocationManager()
    private let router = MapKitRouter()
    private var lastLocation: CLLocation?
    private var lastMovementLocation: CLLocation?
    private var currentSpeed = 0.0
    private var currentCourse: Double?
    private var pendingStart = false
    private var simulate = false
    private var route: NavRoute?
    private var legIndex = 0
    private var milestoneState = MilestoneState()
    private var lastSend = Date.distantPast
    private var offRouteCount = 0
    private var lastReroute = Date.distantPast
    private var isRerouting = false
    private var lastLocationErrorMessage: String?
    private var routingTask: Task<Void, Never>?
    private var routingTimeoutTask: Task<Void, Never>?
    private var simTask: Task<Void, Never>?
    private var etaTask: Task<Void, Never>?
    private var arrivalTeardownTask: Task<Void, Never>?
    private var arrivalGeneration: Int?
    private var arrivalBackgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var routingGeneration = 0

    private let minInterval = NavigationCore.minInterval
    private let arrivalRadius = NavigationCore.routeArrivalRadius

    override init() {
        super.init()
        AppSettings.registerDefaults()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        manager.pausesLocationUpdatesAutomatically = false
        refreshResumableTrip()
    }

    // MARK: - Thuộc tính tiện cho UI

    var remainingDistanceText: String { Geo.format(remainingDistance) }
    var remainingTimeText: String { RouteFormatter.formatDuration(remainingTime) }
    var etaText: String { eta.map(RouteFormatter.formatTime) ?? "--:--" }
    var selectedPreviewRoute: NavRoute? {
        guard previewRoutes.indices.contains(selectedRouteIndex) else { return nil }
        return previewRoutes[selectedRouteIndex]
    }
    var isNavigating: Bool { state == .navigating }
    /// Tên gọi tương đương `resumableTrip` cho UI.
    var pendingTrip: PendingTrip? { resumableTrip }

    // MARK: - Chuẩn bị, tìm kiếm

    func prepare() {
        if state == .idle { refreshResumableTrip() }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            let message = NavigationCore.locationPermissionMessage(for: manager.authorizationStatus)
            errorMessage = message
        @unknown default:
            break
        }
    }

    /// Chọn một địa điểm đã lưu (Nhà / Cơ quan / gần đây).
    func selectPlace(_ place: SavedPlace) {
        guard prepareForNewDestination() else { return }
        selectedPlace = place
        destination = place.mapItem
        destination?.name = place.name
        errorMessage = nil
        add("Chọn đích: \(place.name)")
    }

    /// Chọn địa điểm từ kết quả tìm kiếm cổ điển.
    func select(_ place: SavedPlace) {
        selectPlace(place)
    }

    func select(_ item: MKMapItem) {
        guard prepareForNewDestination() else { return }
        selectedPlace = nil
        destination = item
        errorMessage = nil
        add("Chọn đích: \(item.name ?? "không tên")")
    }

    func selectCoordinate(_ c: CLLocationCoordinate2D) {
        guard prepareForNewDestination() else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: c))
        item.name = "Điểm đã chọn"
        selectedPlace = nil
        destination = item
        errorMessage = nil
        add("Chọn đích trên bản đồ")
        let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { [weak self] marks, _ in
            guard let m = marks?.first else { return }
            let name = [m.name, m.thoroughfare, m.subLocality].compactMap { $0 }.first ?? "Điểm đã chọn"
            Task { @MainActor in
                guard let self, self.state == .idle || self.state == .arrived, let dest = self.destination else { return }
                let coord = dest.placemark.coordinate
                guard coord.latitude == c.latitude && coord.longitude == c.longitude else { return }
                dest.name = name
                self.objectWillChange.send()
            }
        }
    }

    private func prepareForNewDestination() -> Bool {
        guard state != .navigating else {
            add("Không thể đổi đích khi đang dẫn đường")
            return false
        }
        if state != .idle { stop(silent: true) }
        if resumableTrip != nil { discardResumableTrip() }
        return true
    }

    // MARK: - Chuyến dở

    /// Đọc lại chuyến dở từ `PlaceStore` (nil nếu quá 6 giờ).
    /// Không nạp chuyến đang chạy dở (đang tính/xem trước/đang đi) như chuyến có thể tiếp tục.
    @discardableResult
    func refreshResumableTrip() -> PendingTrip? {
        guard state == .idle || state == .arrived else { return resumableTrip }
        let trip = PlaceStore.shared.pendingTrip(now: Date())
        resumableTrip = trip
        return trip
    }

    /// Tiếp tục chuyến dở: nạp đích + phương tiện rồi bắt đầu tính tuyến.
    func resumeResumableTrip(simulate: Bool = false) {
        guard state == .idle || state == .arrived else { return }
        guard let trip = PlaceStore.shared.pendingTrip(now: Date()) else {
            resumableTrip = nil
            return
        }
        if state == .arrived { stop(silent: true) }
        resumableTrip = nil
        selectedPlace = trip.place
        destination = trip.place.mapItem
        destination?.name = trip.place.name
        transport = Transport(rawValue: trip.transport) ?? .motorbike
        errorMessage = nil
        add("Tiếp tục chuyến đi đến \(trip.place.name)")
        start(simulate: simulate)
    }

    func discardResumableTrip() {
        PlaceStore.shared.clearPendingTrip()
        resumableTrip = nil
    }

    /// Alias cho UI: đọc lại chuyến dở.
    @discardableResult
    func refreshPendingTrip() -> PendingTrip? {
        refreshResumableTrip()
    }

    /// Alias cho UI: tiếp tục chuyến dở.
    func resumePendingTrip(simulate: Bool = false) {
        resumeResumableTrip(simulate: simulate)
    }

    /// Alias cho UI: bỏ chuyến dở.
    func discardPendingTrip() {
        discardResumableTrip()
    }

    // MARK: - Bắt đầu / xem trước / dừng

    /// Bắt đầu tính tuyến tới đích hiện tại. Thành công sẽ vào `.preview`.
    func start(simulate: Bool) {
        guard destination != nil else {
            errorMessage = "Chưa chọn đích đến."
            add("Chưa chọn đích")
            return
        }
        guard state == .idle || state == .arrived else { return }
        if state == .arrived { stop(silent: true) }
        resetForNewTrip()
        self.simulate = simulate
        simulating = simulate
        state = .routing
        summary = "Đang tính tuyến…"
        pendingStart = true
        errorMessage = nil
        warningMessage = nil
        lastLocationErrorMessage = nil
        if AppSettings.bandEnabled, tester?.permissionDenied == true {
            errorMessage = NavigationCore.notificationPermissionMessage
            add(NavigationCore.notificationPermissionMessage)
        }
        startRoutingTimeout()
        let status = manager.authorizationStatus
        if simulate,
           let l = lastLocation,
           l.horizontalAccuracy >= 0,
           Date().timeIntervalSince(l.timestamp) < 60 {
            pendingStart = false
            cancelRoutingTimeout()
            startRoutingRequest(from: l.coordinate, isReroute: false)
            return
        }
        switch status {
        case .denied, .restricted:
            fail(NavigationCore.locationPermissionMessage(for: status))
            return
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            break
        }
        if simulate {
            manager.allowsBackgroundLocationUpdates = false
        }
        manager.startUpdatingLocation()
        if let l = lastLocation, l.horizontalAccuracy >= 0, Date().timeIntervalSince(l.timestamp) < 20 {
            handle(l)
        }
    }

    /// Chọn một tuyến trong danh sách xem trước.
    func selectPreviewRoute(_ index: Int) {
        guard state == .preview, previewRoutes.indices.contains(index) else { return }
        selectedRouteIndex = index
        applyRoute(previewRoutes[index])
        add("Chọn tuyến \(index + 1)/\(previewRoutes.count)")
    }

    /// Alias ngắn gọn của `selectPreviewRoute(_:)`.
    func selectRoute(_ index: Int) {
        selectPreviewRoute(index)
    }

    /// Xác nhận tuyến đang chọn và bắt đầu dẫn đường.
    func startNavigation() {
        guard state == .preview, let r = route, let dest = destination else { return }
        pendingStart = false
        errorMessage = nil
        legIndex = 0
        milestoneState = MilestoneState(legIndex: 0)
        offRouteCount = 0
        isRerouting = false
        lastSend = .distantPast
        applyRoute(r)
        state = .navigating
        if !simulate {
            savePendingTrip(destination: dest)
        }
        if simulate {
            manager.stopUpdatingLocation()
            manager.allowsBackgroundLocationUpdates = false
            keeper.stop()
            simulating = true
            startEtaTimer()
            startSimulation(route: r)
        } else {
            simulating = false
            keeper.start()
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
            startEtaTimer()
        }
        add("Bắt đầu dẫn đường: \(summary)")
        let body = RouteFormatter.notificationBody(
            instruction: r.legs.first?.endText ?? "",
            then: thenInstruction
        )
        let safeBody = body.isEmpty
            ? RouteFormatter.notificationSummary(distance: r.distance, expectedTravelTime: r.expectedTravelTime, hasHighways: r.hasHighways)
            : body
        notifyNavigation(title: "↑ Xuất phát", body: safeBody, spoken: "Bắt đầu dẫn đường.", force: true)
        if !simulate, state == .navigating, let l = lastLocation, Date().timeIntervalSince(l.timestamp) < 10 {
            handle(l)
        }
    }

    /// Dừng dẫn đường và dọn tài nguyên. `silent` để không ghi log "Đã dừng".
    func stop(silent: Bool = false) {
        let wasActive = state != .idle
        let hadTrip = state == .routing || state == .preview || state == .navigating || state == .arrived
        cancelArrivalWait()
        routingGeneration += 1
        routingTask?.cancel()
        routingTask = nil
        routingTimeoutTask?.cancel()
        routingTimeoutTask = nil
        simTask?.cancel()
        simTask = nil
        etaTask?.cancel()
        etaTask = nil
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        keeper.stop()
        SpeechAnnouncer.shared.stop()
        if hadTrip {
            PlaceStore.shared.clearPendingTrip()
            resumableTrip = nil
            tester?.clearNavigationNotifications()
        }
        pendingStart = false
        simulate = false
        simulating = false
        route = nil
        previewRoutes = []
        selectedRouteIndex = 0
        routeCoords = []
        hasHighways = false
        warningMessage = nil
        errorMessage = nil
        lastLocationErrorMessage = nil
        legIndex = 0
        milestoneState = MilestoneState()
        lastSend = Date.distantPast
        offRouteCount = 0
        isRerouting = false
        lastMovementLocation = nil
        currentSpeed = 0
        currentCourse = nil
        if wasActive && !silent { add("Đã dừng dẫn đường") }
        state = .idle
        glyph = "–"
        distanceText = ""
        instruction = ""
        thenInstruction = ""
        remainingDistance = 0
        remainingTime = 0
        eta = nil
        summary = ""
    }

    // MARK: - Tính tuyến

    private func startRoutingRequest(from coordinate: CLLocationCoordinate2D, isReroute: Bool) {
        guard let dest = destination else {
            if !isReroute { fail("Chưa chọn đích đến.") }
            return
        }
        if !isReroute, state == .routing {
            // Đã có toạ độ để gọi MKDirections: không cần GPS nữa trong lúc chờ mạng.
            manager.stopUpdatingLocation()
            manager.allowsBackgroundLocationUpdates = false
        }
        routingGeneration += 1
        let generation = routingGeneration
        routingTask?.cancel()
        let transport = self.transport
        let avoidHighways = AppSettings.avoidHighways
        let avoidTolls = AppSettings.avoidTolls
        let router = self.router
        routingTask = Task { [weak self] in
            do {
                let routes = try await router.routes(
                    from: coordinate,
                    to: dest,
                    transport: transport,
                    avoidHighways: avoidHighways,
                    avoidTolls: avoidTolls,
                    alternateRoutes: true
                )
                guard !Task.isCancelled else { return }
                guard let self, self.routingGeneration == generation else { return }
                self.handleRoutes(routes, from: coordinate, isReroute: isReroute)
            } catch {
                guard !Task.isCancelled else { return }
                guard let self, self.routingGeneration == generation else { return }
                self.handleRoutingError(error, isReroute: isReroute)
            }
        }
    }

    private func startRoutingTimeout() {
        routingTimeoutTask?.cancel()
        let generation = routingGeneration
        routingTimeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled, let self else { return }
            guard self.routingGeneration == generation, self.state == .routing, self.pendingStart else { return }
            self.fail("Không lấy được vị trí để tính tuyến. Kiểm tra quyền vị trí và GPS rồi thử lại.")
        }
    }

    private func cancelRoutingTimeout() {
        routingTimeoutTask?.cancel()
        routingTimeoutTask = nil
    }

    private func handleRoutes(_ raw: [NavRoute], from coordinate: CLLocationCoordinate2D, isReroute: Bool) {
        let routes = raw.filter { !$0.legs.isEmpty }
        if isReroute {
            isRerouting = false
            guard state == .navigating else { return }
            guard let first = routes.first else {
                handleRoutingError(RouterError.noRoute, isReroute: true)
                return
            }
            previewRoutes = routes
            selectedRouteIndex = 0
            applyRoute(first)
            offRouteCount = 0
            lastReroute = Date()
            errorMessage = nil
            lastLocationErrorMessage = nil
            add("Đã tính lại tuyến: \(summary)")
            let body = RouteFormatter.notificationBody(
                instruction: first.legs.first?.endText ?? "",
                then: thenInstruction
            )
            let safeBody = body.isEmpty
                ? RouteFormatter.notificationSummary(distance: first.distance, expectedTravelTime: first.expectedTravelTime, hasHighways: first.hasHighways)
                : body
            notifyNavigation(title: "○ Tính lại tuyến", body: safeBody, spoken: "Đã tính lại tuyến.", force: true)
            if simulate {
                startSimulation(route: first)
            }
            return
        }
        guard state == .routing else { return }
        pendingStart = false
        cancelRoutingTimeout()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        guard let first = routes.first else {
            handleRoutingError(RouterError.noRoute, isReroute: false)
            return
        }
        previewRoutes = routes
        selectedRouteIndex = 0
        state = .preview
        applyRoute(first)
        add("Tuyến: \(summary)")
        _ = coordinate
    }

    private func handleRoutingError(_ error: Error, isReroute: Bool) {
        let message = NavigationCore.routeErrorMessage(error)
        if isReroute {
            isRerouting = false
            guard state == .navigating else { return }
            errorMessage = message
            add("\(message) — giữ chuyến và sẽ thử lại sau")
            return
        }
        fail(message)
    }

    private func applyRoute(_ r: NavRoute) {
        route = r
        routeCoords = r.coords
        hasHighways = r.hasHighways
        warningMessage = r.hasHighways ? "Tuyến đường có đoạn cao tốc." : nil
        summary = RouteFormatter.summary(
            distance: r.distance,
            expectedTravelTime: r.expectedTravelTime,
            legs: r.legs.count,
            hasHighways: r.hasHighways
        )
        legIndex = 0
        milestoneState = MilestoneState(legIndex: 0)
        let total = r.polylineLength > 0 ? r.polylineLength : r.distance
        remainingDistance = total
        remainingTime = r.expectedTravelTime
        eta = Date().addingTimeInterval(r.expectedTravelTime)
        if let first = r.legs.first {
            glyph = first.endManeuver.glyph
            distanceText = Geo.format(first.distance)
            instruction = first.endText
            thenInstruction = computeThenInstruction(for: r, legIndex: 0)
        } else {
            glyph = "–"
            distanceText = ""
            instruction = ""
            thenInstruction = ""
        }
    }

    private func computeThenInstruction(for route: NavRoute, legIndex: Int) -> String {
        let next = legIndex + 1
        guard next < route.legs.count else { return "" }
        let nextLeg = route.legs[next]
        return NavigationCore.thenInstruction(
            distanceBetween: nextLeg.distance,
            nextManeuver: nextLeg.endManeuver,
            nextText: nextLeg.endText
        )
    }

    private func fail(_ message: String) {
        cancelArrivalWait()
        routingGeneration += 1
        routingTask?.cancel()
        routingTask = nil
        routingTimeoutTask?.cancel()
        routingTimeoutTask = nil
        simTask?.cancel()
        simTask = nil
        etaTask?.cancel()
        etaTask = nil
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        keeper.stop()
        SpeechAnnouncer.shared.stop()
        pendingStart = false
        simulate = false
        simulating = false
        route = nil
        previewRoutes = []
        selectedRouteIndex = 0
        routeCoords = []
        hasHighways = false
        warningMessage = nil
        legIndex = 0
        milestoneState = MilestoneState()
        lastSend = Date.distantPast
        offRouteCount = 0
        isRerouting = false
        lastMovementLocation = nil
        currentSpeed = 0
        currentCourse = nil
        state = .idle
        glyph = "–"
        distanceText = ""
        instruction = ""
        thenInstruction = ""
        remainingDistance = 0
        remainingTime = 0
        eta = nil
        summary = message
        errorMessage = message
        add(message)
    }

    private func resetForNewTrip() {
        cancelArrivalWait()
        routingGeneration += 1
        routingTask?.cancel()
        routingTask = nil
        routingTimeoutTask?.cancel()
        routingTimeoutTask = nil
        simTask?.cancel()
        simTask = nil
        etaTask?.cancel()
        etaTask = nil
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        keeper.stop()
        SpeechAnnouncer.shared.stop()
        pendingStart = false
        simulate = false
        simulating = false
        route = nil
        previewRoutes = []
        selectedRouteIndex = 0
        routeCoords = []
        hasHighways = false
        warningMessage = nil
        legIndex = 0
        milestoneState = MilestoneState()
        lastSend = Date.distantPast
        offRouteCount = 0
        lastReroute = Date.distantPast
        isRerouting = false
        lastMovementLocation = nil
        currentSpeed = 0
        currentCourse = nil
        remainingDistance = 0
        remainingTime = 0
        eta = nil
        glyph = "–"
        distanceText = ""
        instruction = ""
        thenInstruction = ""
        summary = ""
    }

    // MARK: - Xử lý vị trí

    private func handle(_ location: CLLocation) {
        let hAccuracy = location.horizontalAccuracy
        if hAccuracy < 0 { return }
        if state == .navigating && !simulate && !NavigationCore.isAcceptableAccuracy(hAccuracy) {
            return
        }
        lastLocation = location
        if !(simulate && state == .navigating) {
            userCoord = location.coordinate
            accuracy = hAccuracy
        }
        if pendingStart {
            pendingStart = false
            cancelRoutingTimeout()
            lastMovementLocation = location
            startRoutingRequest(from: location.coordinate, isReroute: false)
            return
        }
        guard state == .navigating, !simulate else { return }
        var speed = location.speed
        if !(speed >= 0) {
            if let prev = lastMovementLocation {
                let dt = location.timestamp.timeIntervalSince(prev.timestamp)
                speed = NavigationCore.fallbackSpeed(
                    distanceFromPrevious: prev.distance(from: location),
                    dt: dt,
                    currentSpeed: currentSpeed
                )
            } else {
                speed = currentSpeed
            }
        }
        if speed.isFinite && speed >= 0 {
            currentSpeed = speed
        }
        let course = (location.course >= 0 && location.course <= 360) ? location.course : nil
        currentCourse = course
        lastMovementLocation = location
        if let message = lastLocationErrorMessage, errorMessage == message {
            errorMessage = nil
            lastLocationErrorMessage = nil
        }
        process(location.coordinate, speed: currentSpeed, course: course)
    }

    private func process(_ coordinate: CLLocationCoordinate2D, speed: Double? = nil, course: Double? = nil) {
        guard state == .navigating, let route else { return }
        let effectiveSpeed = max(0, speed ?? currentSpeed)
        currentSpeed = effectiveSpeed
        let legsCoords = route.legs.map(\.coords)
        let current = max(0, min(legIndex, max(route.legs.count - 1, 0)))
        guard let match = NavigationCore.selectLeg(
            coordinate: coordinate,
            course: course ?? currentCourse,
            speed: effectiveSpeed,
            legs: legsCoords,
            currentIndex: current
        ) else { return }
        if match.index != legIndex {
            legIndex = match.index
            milestoneState = MilestoneState(legIndex: legIndex)
        }
        let leg = route.legs[legIndex]
        let last = route.legs.count - 1
        let remainingInLeg = max(0, match.remaining)
        let suffixDistance: Double
        if legIndex + 1 < route.legs.count {
            suffixDistance = route.legs[(legIndex + 1)...].reduce(0.0) { $0 + Geo.length($1.coords) }
        } else {
            suffixDistance = 0
        }
        let totalLength = max(route.polylineLength, 1)
        remainingDistance = max(0, remainingInLeg + suffixDistance)
        remainingTime = NavigationCore.remainingTime(
            expected: route.expectedTravelTime,
            totalDistance: totalLength,
            remaining: remainingDistance
        )
        eta = Date().addingTimeInterval(remainingTime)
        glyph = leg.endManeuver.glyph
        distanceText = Geo.format(remainingInLeg)
        instruction = leg.endText
        thenInstruction = computeThenInstruction(for: route, legIndex: legIndex)

        if match.off > NavigationCore.rerouteOffThreshold {
            offRouteCount += 1
            if offRouteCount >= 3,
               Date().timeIntervalSince(lastReroute) > NavigationCore.rerouteRetryInterval,
               !isRerouting {
                lastReroute = Date()
                isRerouting = true
                add("Lệch tuyến \(Int(match.off.rounded())) m, tính lại")
                startRoutingRequest(from: coordinate, isReroute: true)
                return
            }
        } else {
            offRouteCount = 0
        }

        if legIndex == last, remainingInLeg <= arrivalRadius, match.off <= 60 {
            arrive()
            return
        }

        let decision = NavigationCore.nextMilestone(
            state: milestoneState,
            legIndex: legIndex,
            remaining: remainingInLeg,
            transport: transport,
            speed: effectiveSpeed,
            speedBased: AppSettings.speedBasedMilestones
        )
        if let decision {
            let title = RouteFormatter.turnTitle(maneuver: leg.endManeuver, distance: remainingInLeg)
            let body = RouteFormatter.notificationBody(instruction: leg.endText, then: thenInstruction)
            let spoken = RouteFormatter.speechText(maneuver: leg.endManeuver, distance: remainingInLeg, instruction: leg.endText)
            if notifyNavigation(title: title, body: body, spoken: spoken, force: false, isFinalMilestone: decision.isFinal) {
                NavigationCore.markMilestone(decision, state: &milestoneState, legIndex: legIndex)
            }
        }
    }

    private func arrive() {
        etaTask?.cancel()
        etaTask = nil
        simTask?.cancel()
        simTask = nil
        routingGeneration += 1
        let generation = routingGeneration
        routingTask?.cancel()
        routingTask = nil
        routingTimeoutTask?.cancel()
        routingTimeoutTask = nil
        state = .arrived
        remainingDistance = 0
        remainingTime = 0
        eta = Date()
        glyph = Maneuver.arrive.glyph
        distanceText = ""
        instruction = Maneuver.arrive.fallbackText
        thenInstruction = ""
        PlaceStore.shared.clearPendingTrip()
        resumableTrip = nil
        add("Đã đến nơi")
        // Giữ GPS/audio tới khi gửi xong thông báo đến nơi (và đọc xong nếu bật giọng nói).
        beginArrivalDelivery(generation: generation)
    }

    private func cancelArrivalWait() {
        arrivalGeneration = nil
        arrivalTeardownTask?.cancel()
        arrivalTeardownTask = nil
        if arrivalBackgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(arrivalBackgroundTask)
            arrivalBackgroundTask = .invalid
        }
    }

    private func beginArrivalDelivery(generation: Int) {
        cancelArrivalWait()
        arrivalGeneration = generation
        arrivalBackgroundTask = UIApplication.shared.beginBackgroundTask(withName: "HmapArrival") { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.finishArrivalDelivery(generation: generation)
            }
        }
        arrivalTeardownTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.finishArrivalDelivery(generation: generation)
        }
        if let tester {
            tester.clearNavigationNotifications { [weak self] in
                self?.deliverArrivalNotification(generation: generation)
            }
        } else {
            deliverArrivalNotification(generation: generation)
        }
    }

    private func deliverArrivalNotification(generation: Int) {
        guard arrivalGeneration == generation, state == .arrived else { return }
        let name = destination?.name ?? ""
        notifyNavigation(
            title: "★ Đã đến nơi",
            body: name,
            spoken: "Đã đến nơi.",
            force: true
        ) { [weak self] in
            self?.finishArrivalDelivery(generation: generation)
        }
    }

    private func finishArrivalDelivery(generation: Int) {
        guard arrivalGeneration == generation else { return }
        arrivalGeneration = nil
        arrivalTeardownTask?.cancel()
        arrivalTeardownTask = nil
        if arrivalBackgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(arrivalBackgroundTask)
            arrivalBackgroundTask = .invalid
        }
        guard state == .arrived, routingGeneration == generation else { return }
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        keeper.stop()
        SpeechAnnouncer.shared.stop()
    }

    // MARK: - Thông báo / giọng nói

    /// Gửi thông báo (và đọc nếu bật giọng nói). Trả về true nếu đã gửi/đến hạn.
    @discardableResult
    private func notifyNavigation(
        title: String,
        body: String,
        spoken: String? = nil,
        force: Bool = false,
        isFinalMilestone: Bool = false,
        onComplete: (@MainActor () -> Void)? = nil
    ) -> Bool {
        let safeTitle = RouteFormatter.asciiText(title)
        let safeBody = RouteFormatter.asciiText(body)
        let safeSpoken = spoken.map { RouteFormatter.asciiText($0) }
        let bandEnabled = AppSettings.bandEnabled
        if bandEnabled, tester?.permissionDenied == true {
            errorMessage = NavigationCore.notificationPermissionMessage
        }
        if !force && !isFinalMilestone {
            if Date().timeIntervalSince(lastSend) < minInterval {
                onComplete?()
                return false
            }
        }
        lastSend = Date()
        let sentPart = bandEnabled && tester != nil
        let shouldSpeak = AppSettings.voiceEnabled
            && !(safeSpoken?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        if sentPart {
            add("Gửi: \(safeTitle) | \(safeBody)")
        }
        if let onComplete {
            let parts = (sentPart ? 1 : 0) + (shouldSpeak ? 1 : 0)
            if parts == 0 {
                onComplete()
            } else {
                let tracker = DeliveryTracker(parts: parts, onComplete: onComplete)
                if sentPart {
                    tester?.send(
                        title: safeTitle,
                        body: safeBody,
                        identifier: UUID().uuidString,
                        sound: !AppSettings.muteNotificationSound
                    ) {
                        tracker.partDone()
                    }
                }
                if shouldSpeak, let safeSpoken {
                    SpeechAnnouncer.shared.speak(safeSpoken) {
                        tracker.partDone()
                    }
                }
            }
        } else {
            if sentPart {
                tester?.send(
                    title: safeTitle,
                    body: safeBody,
                    identifier: UUID().uuidString,
                    sound: !AppSettings.muteNotificationSound
                )
            }
            if shouldSpeak, let safeSpoken {
                SpeechAnnouncer.shared.speak(safeSpoken)
            }
        }
        return true
    }

    // MARK: - Mô phỏng

    private func startSimulation(route: NavRoute) {
        simTask?.cancel()
        guard route.coords.count > 1 else {
            if state == .navigating { arrive() }
            return
        }
        let points = route.coords
        simTask = Task { [weak self] in
            var index = 0
            var position = points[0]
            var lastPosition = points[0]
            while !Task.isCancelled, index < points.count - 1 {
                guard let self else { return }
                var move = max(1, self.simSpeed)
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
                let course = Geo.bearing(lastPosition, position)
                lastPosition = position
                self.userCoord = position
                self.accuracy = nil
                self.currentSpeed = self.simSpeed
                self.process(position, speed: self.simSpeed, course: course)
                if self.state != .navigating { return }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            // Hết toạ độ tuyến mà vẫn đang dẫn đường: kết thúc như đã đến nơi.
            guard !Task.isCancelled, let self, self.state == .navigating else { return }
            self.arrive()
        }
    }

    private func startEtaTimer() {
        etaTask?.cancel()
        etaTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                guard self.state == .navigating else { return }
                self.eta = Date().addingTimeInterval(self.remainingTime)
            }
        }
    }

    // MARK: - Lưu chuyến dở

    private func savePendingTrip(destination item: MKMapItem) {
        let place = selectedPlace ?? SavedPlace(mapItem: item, fallbackName: "Điểm đã chọn")
        PlaceStore.shared.savePendingTrip(PendingTrip(place: place, transport: transport))
        resumableTrip = nil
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
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.preciseLocation = precise
            if !precise {
                self.add("Vị trí đang ở chế độ gần đúng: bật \"Vị trí chính xác\" trong Cài đặt")
            }
            switch status {
            case .denied, .restricted:
                let message = NavigationCore.locationPermissionMessage(for: status)
                if self.state == .routing || self.state == .navigating || self.state == .preview {
                    self.fail(message)
                } else {
                    self.errorMessage = message
                    self.add(message)
                }
            case .authorizedAlways, .authorizedWhenInUse:
                if self.state == .routing && self.pendingStart {
                    self.manager.startUpdatingLocation()
                } else if self.state == .idle {
                    self.manager.requestLocation()
                }
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = NavigationCore.locationErrorMessage(error)
        let clCode = (error as? CLError)?.code
        let denied = clCode == .denied
        let locationUnknown = clCode == .locationUnknown
        Task { @MainActor in
            if denied {
                let permissionMessage = NavigationCore.locationPermissionMessage(for: .denied)
                if self.state == .routing || self.state == .navigating || self.state == .preview {
                    self.fail(permissionMessage)
                } else {
                    self.errorMessage = permissionMessage
                    self.add(permissionMessage)
                }
                return
            }
            if locationUnknown && self.state == .routing && self.pendingStart {
                // Đang chờ vị trí đầu tiên: để timeout xử lý, không fail ngay.
                return
            }
            if self.state == .arrived {
                return
            }
            if self.state == .routing {
                if !self.pendingStart {
                    // Đã có vị trí, đang gọi MKDirections: tắt GPS, không huỷ request.
                    self.manager.stopUpdatingLocation()
                    self.manager.allowsBackgroundLocationUpdates = false
                    self.add("Vị trí lỗi khi đang tính tuyến (bỏ qua): \(message)")
                    return
                }
                self.fail(message)
            } else if self.state == .navigating {
                self.lastLocationErrorMessage = message
                self.errorMessage = message
                self.add("Vị trí lỗi: \(message)")
            } else {
                self.add("Vị trí lỗi: \(message)")
                self.lastLocationErrorMessage = message
                self.errorMessage = message
            }
        }
    }
}

@MainActor
private final class DeliveryTracker {
    private var remaining: Int
    private var finished = false
    private let onComplete: (@MainActor () -> Void)?

    init(parts: Int, onComplete: (@MainActor () -> Void)?) {
        self.remaining = parts
        self.onComplete = onComplete
    }

    func partDone() {
        guard !finished else { return }
        remaining -= 1
        if remaining <= 0 {
            finished = true
            onComplete?()
        }
    }
}
