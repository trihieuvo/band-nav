import SwiftUI
import MapKit
import UIKit

struct NavView: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester
    @EnvironmentObject private var places: PlaceStore
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.keepScreenOn) private var keepScreenOn = true

    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showSettings = false
    @State private var showResumeAlert = false
    @State private var followsUser = true

    var body: some View {
        ZStack {
            mapLayer
            overlay
        }
        .sheet(isPresented: $showSettings) {
            ContentView()
                .environmentObject(nav)
                .environmentObject(tester)
                .environmentObject(places)
        }
        .alert("Tiếp tục chuyến đi?", isPresented: $showResumeAlert) {
            Button("Tiếp tục") {
                nav.resumeResumableTrip(simulate: false)
            }
            Button("Mô phỏng") {
                nav.resumeResumableTrip(simulate: true)
            }
            Button("Bỏ qua", role: .destructive) {
                nav.discardResumableTrip()
            }
        } message: {
            resumeMessage
        }
        .onAppear {
            nav.tester = tester
            tester.refreshAuthorization()
            nav.prepare()
            nav.refreshResumableTrip()
            if nav.resumableTrip != nil {
                showResumeAlert = true
            }
            updateIdleTimer()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: nav.state) { _, state in
            handleStateChange(state)
            updateIdleTimer()
        }
        .onChange(of: nav.selectedRouteIndex) { _, _ in
            if nav.state == .preview {
                fitPreviewRoute()
            }
        }
        .onChange(of: scenePhase) { _, _ in
            updateIdleTimer()
        }
        .onChange(of: keepScreenOn) { _, _ in
            updateIdleTimer()
        }
        .onChange(of: userCoordKey) { _, _ in
            followUserIfNeeded()
        }
        .onChange(of: destinationKey) { _, _ in
            focusDestinationIfNeeded()
        }
    }

    // MARK: - Bản đồ

    private var mapLayer: some View {
        MapReader { proxy in
            Map(position: $camera) {
                if nav.simulating, let coordinate = nav.userCoord {
                    Annotation("Bạn", coordinate: coordinate) {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 20, height: 20)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .shadow(radius: 2)
                    }
                } else {
                    UserAnnotation()
                }
                if nav.state == .preview {
                    ForEach(alternateRouteIndices, id: \.self) { index in
                        MapPolyline(coordinates: nav.previewRoutes[index].coords)
                            .stroke(Color.gray.opacity(0.65), lineWidth: 6)
                    }
                }
                if nav.routeCoords.count > 1 {
                    MapPolyline(coordinates: nav.routeCoords)
                        .stroke(Color.accentColor, lineWidth: 7)
                }
                if let destination = nav.destination {
                    Marker(
                        destination.name ?? "Đích",
                        systemImage: "flag.fill",
                        coordinate: destination.placemark.coordinate
                    )
                    .tint(.red)
                }
            }
            .mapControls {
                MapCompass()
            }
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.55, maximumDistance: 12)
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
                    .onEnded { value in
                        guard nav.state == .idle else { return }
                        if case .second(true, let dragOpt) = value {
                            guard let drag = dragOpt else { return }
                            if let coordinate = proxy.convert(drag.location, from: .local) {
                                nav.selectCoordinate(coordinate)
                            }
                        }
                    }
            )
            .ignoresSafeArea()
        }
    }

    private var alternateRouteIndices: [Int] {
        nav.previewRoutes.indices.filter { $0 != nav.selectedRouteIndex }
    }

    // MARK: - Lớp giao diện theo trạng thái

    @ViewBuilder
    private var overlay: some View {
        switch nav.state {
        case .idle:
            DestinationOverlay(onOpenSettings: { showSettings = true })
        case .routing:
            RoutingOverlay()
        case .preview:
            PreviewOverlay()
        case .navigating:
            NavigatingOverlay(onRecenter: recenter, onOverview: showOverview)
        case .arrived:
            ArrivedOverlay()
        }
    }

    @ViewBuilder
    private var resumeMessage: some View {
        if let trip = nav.resumableTrip {
            Text("Chuyến đi đến \(trip.place.name) (\(trip.transport)) chưa hoàn tất. Tiếp tục?")
        } else {
            Text("Có chuyến đi chưa hoàn tất. Tiếp tục?")
        }
    }

    // MARK: - Camera

    private var userCoordKey: String {
        guard let c = nav.userCoord else { return "" }
        return "\(c.latitude),\(c.longitude)"
    }

    private var destinationKey: String {
        guard let c = nav.destination?.placemark.coordinate else { return "" }
        return "\(c.latitude),\(c.longitude)"
    }

    private func handleStateChange(_ state: NavigationEngine.State) {
        switch state {
        case .idle:
            followsUser = true
        case .routing:
            followsUser = true
            showSettings = false
        case .preview:
            followsUser = true
            fitPreviewRoute()
        case .navigating:
            followsUser = true
            showSettings = false
            followUserIfNeeded()
        case .arrived:
            followsUser = false
            fitRouteOverview()
        }
    }

    private func followUserIfNeeded() {
        guard nav.state == .navigating, followsUser else { return }
        if let coordinate = nav.userCoord {
            camera = .camera(MapCamera(centerCoordinate: coordinate, distance: 700))
        } else {
            camera = .userLocation(fallback: .automatic)
        }
    }

    private func recenter() {
        followsUser = true
        followUserIfNeeded()
    }

    private func fitPreviewRoute() {
        if let route = nav.selectedPreviewRoute, let region = MapRegion.fitting(route.coords) {
            camera = .region(region)
        } else if let region = MapRegion.fitting(nav.routeCoords) {
            camera = .region(region)
        }
    }

    private func showOverview() {
        followsUser = false
        fitRouteOverview()
    }

    private func fitRouteOverview() {
        var coords = nav.routeCoords
        if let user = nav.userCoord {
            coords.append(user)
        }
        if let destination = nav.destination?.placemark.coordinate {
            coords.append(destination)
        }
        if let region = MapRegion.fitting(coords) {
            camera = .region(region)
        }
    }

    private func focusDestinationIfNeeded() {
        guard nav.state == .idle, let coordinate = nav.destination?.placemark.coordinate else { return }
        camera = .region(
            MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 3000,
                longitudinalMeters: 3000
            )
        )
    }

    private func updateIdleTimer() {
        let shouldKeepOn = nav.state == .navigating && keepScreenOn && scenePhase == .active
        UIApplication.shared.isIdleTimerDisabled = shouldKeepOn
    }
}
