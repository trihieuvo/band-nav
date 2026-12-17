import SwiftUI
import MapKit

struct NavView: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var showLog = false

    var body: some View {
        ZStack(alignment: .bottom) {
            MapReader { proxy in
                Map(position: $camera) {
                    if nav.simulating, let c = nav.userCoord {
                        Annotation("", coordinate: c) {
                            Circle().fill(.blue).frame(width: 18, height: 18)
                                .overlay(Circle().stroke(.white, lineWidth: 3))
                                .shadow(radius: 2)
                        }
                    } else {
                        UserAnnotation()
                    }
                    if nav.routeCoords.count > 1 {
                        MapPolyline(coordinates: nav.routeCoords)
                            .stroke(.blue, lineWidth: 6)
                    }
                    if let d = nav.destination {
                        Marker(d.name ?? "Đích", systemImage: "flag.fill", coordinate: d.placemark.coordinate)
                            .tint(.red)
                    }
                }
                .mapControls { MapUserLocationButton(); MapCompass() }
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        if let c = proxy.convert(value.location, from: .local) {
                            nav.selectCoordinate(c)
                        }
                    }
                )
            }
            .ignoresSafeArea(edges: .top)

            VStack(spacing: 8) {
                searchBar
                Spacer()
                panel
            }
            .padding(8)
        }
        .sheet(isPresented: $showLog) {
            List(Array(nav.log.enumerated()), id: \.offset) { _, line in
                Text(line).font(.system(.caption, design: .monospaced))
            }
        }
        .onAppear {
            nav.tester = tester
            nav.prepare()
        }
        .onChange(of: nav.state) { _, state in
            if state == .navigating, !nav.simulating {
                camera = .userLocation(followsHeading: true, fallback: .automatic)
            } else if state == .idle {
                camera = .userLocation(fallback: .automatic)
            }
        }
        .onChange(of: nav.userCoord?.latitude) { _, _ in
            if nav.simulating, nav.state == .navigating, let c = nav.userCoord {
                camera = .camera(MapCamera(centerCoordinate: c, distance: 800))
            }
        }
        .onChange(of: nav.destination?.placemark.coordinate.latitude) { _, _ in
            if nav.state == .idle, let c = nav.destination?.placemark.coordinate {
                camera = .region(MKCoordinateRegion(center: c, latitudinalMeters: 2000, longitudinalMeters: 2000))
            }
        }
    }

    private var searchBar: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Tìm địa điểm, hoặc chạm vào bản đồ", text: $nav.query)
                    .submitLabel(.search)
                    .onSubmit { nav.search() }
                if !nav.query.isEmpty {
                    Button { nav.query = ""; nav.results = [] } label: { Image(systemName: "xmark.circle.fill") }
                }
            }
            .padding(10)
            if !nav.results.isEmpty {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(nav.results, id: \.self) { item in
                            Button { nav.select(item) } label: {
                                VStack(alignment: .leading) {
                                    Text(item.name ?? "Không tên").foregroundStyle(.primary)
                                    Text(item.placemark.title ?? "").font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                            }
                            Divider()
                        }
                    }
                }
                .frame(maxHeight: 240)
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var panel: some View {
        VStack(spacing: 10) {
            if nav.state == .navigating || nav.state == .arrived {
                HStack(spacing: 16) {
                    Text(nav.glyph).font(.system(size: 48))
                    VStack(alignment: .leading) {
                        Text(nav.distanceText).font(.title2.bold())
                        Text(nav.instruction).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Text(nav.summary).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
            } else if let d = nav.destination {
                Label(d.name ?? "Đã chọn", systemImage: "mappin.circle.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Tìm địa điểm hoặc chạm vào bản đồ để chọn đích")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            if let a = nav.accuracy {
                Text("Vị trí ±\(Int(a)) m" + (nav.preciseLocation ? "" : " · đang ở chế độ gần đúng"))
                    .font(.caption2).foregroundStyle(nav.preciseLocation ? Color.secondary : Color.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Picker("Phương tiện", selection: $nav.transport) {
                ForEach(Transport.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                if nav.state == .idle {
                    Button("Bắt đầu") { begin(simulate: false) }
                        .buttonStyle(.borderedProminent)
                        .disabled(nav.destination == nil)
                    Button("Mô phỏng") { begin(simulate: true) }
                        .buttonStyle(.bordered)
                        .disabled(nav.destination == nil)
                } else {
                    Button("Dừng", role: .destructive) { nav.stop() }
                        .buttonStyle(.borderedProminent)
                }
                Spacer()
                Button { showLog = true } label: { Image(systemName: "list.bullet") }
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func begin(simulate: Bool) {
        if !tester.authorized { tester.requestAuthorization() }
        nav.start(simulate: simulate)
    }
}
