import SwiftUI
import MapKit

/// Màn Chọn đích: tìm kiếm gợi ý, Nhà / Cơ quan / gần đây, chọn phương tiện và bắt đầu.
/// Không có chạm một lần trên bản đồ; ghim bằng nhấn giữ (xử lý ở NavView).
struct DestinationOverlay: View {
    @EnvironmentObject private var nav: NavigationEngine
    @EnvironmentObject private var tester: NotificationTester
    @EnvironmentObject private var places: PlaceStore

    let onOpenSettings: () -> Void

    @StateObject private var completer = SearchCompleter()
    @FocusState private var searchFocused: Bool
    @State private var resolving = false
    @State private var resolveError: String?

    var body: some View {
        VStack(spacing: 10) {
            topBar
            if let message = nav.errorMessage {
                ErrorBanner(message: message, onDismiss: { nav.errorMessage = nil })
            }
            searchBox
            if hasQuery {
                suggestionsPanel
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                bottomPanel
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .onAppear {
            if let c = nav.userCoord {
                completer.setRegion(around: c)
            }
        }
        .onChange(of: completer.query) { _, _ in
            resolveError = nil
        }
        .onChange(of: userCoordKey) { _, _ in
            if let c = nav.userCoord {
                completer.setRegion(around: c)
            }
        }
    }

    private var userCoordKey: String {
        guard let c = nav.userCoord else { return "" }
        return "\(c.latitude),\(c.longitude)"
    }

    private var hasQuery: Bool {
        !completer.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var topBar: some View {
        HStack {
            Text("Chọn đích")
                .font(.headline)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
            Spacer()
            SettingsGearButton {
                searchFocused = false
                onOpenSettings()
            }
        }
    }

    private var searchBox: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Tìm địa điểm", text: $completer.query)
                .textFieldStyle(.plain)
                .font(.body)
                .submitLabel(.search)
                .focused($searchFocused)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .onSubmit { resolveFirstSuggestion() }
            if !completer.query.isEmpty {
                Button {
                    completer.clear()
                    resolveError = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Xoá tìm kiếm")
            }
        }
        .padding(.leading, 12)
        .frame(minHeight: 56)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var suggestionsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            if resolving {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Đang lấy địa điểm…")
                        .font(.callout)
                }
                .padding(12)
            }
            if let error = resolveError ?? completer.errorMessage {
                Text(error)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
            }
            if completer.suggestions.isEmpty {
                if !resolving {
                    Text("Nhập tên đường, địa điểm hoặc địa chỉ.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(12)
                }
            } else {
                let items = completer.suggestions
                CappedScrollView(maxHeight: 300) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.offset) { item in
                            suggestionRow(item.element, showDivider: item.offset < items.count - 1)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func suggestionRow(_ suggestion: MKLocalSearchCompletion, showDivider: Bool) -> some View {
        SuggestionRow(
            title: suggestion.title,
            subtitle: suggestion.subtitle
        ) {
            resolve(suggestion)
        }
        .disabled(resolving)
        if showDivider {
            Divider()
        }
    }

    private var bottomPanel: some View {
        CappedScrollView(maxHeight: 430, defaultAnchor: .bottom) {
            VStack(spacing: 10) {
                if !nav.preciseLocation && nav.userCoord != nil {
                    WarningBanner(message: "Vị trí đang ở chế độ gần đúng. Bật Vị trí chính xác trong Cài đặt để dẫn đường chính xác hơn.")
                }
                savedPlacesCard
                if let destination = nav.destination {
                    destinationCard(destination)
                } else {
                    hintCard
                }
            }
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var savedPlacesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Đã lưu")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if hasSavedPlaces {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let home = places.home {
                            SavedPlaceChip(
                                title: "Nhà",
                                subtitle: home.address.isEmpty ? home.name : home.address,
                                symbol: "house.fill"
                            ) {
                                selectSaved(home)
                            }
                        }
                        if let work = places.work {
                            SavedPlaceChip(
                                title: "Cơ quan",
                                subtitle: work.address.isEmpty ? work.name : work.address,
                                symbol: "briefcase.fill"
                            ) {
                                selectSaved(work)
                            }
                        }
                        ForEach(places.recents) { place in
                            SavedPlaceChip(
                                title: place.name,
                                subtitle: place.address,
                                symbol: "clock.arrow.circlepath"
                            ) {
                                selectSaved(place)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            } else {
                Text("Chưa có Nhà, Cơ quan hoặc điểm gần đây.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
    }

    private var hasSavedPlaces: Bool {
        places.home != nil || places.work != nil || !places.recents.isEmpty
    }

    private var hintCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Giữ tay trên bản đồ để ghim điểm đến", systemImage: "mappin.and.ellipse")
                .font(.headline)
            Text("Hoặc tìm địa điểm, chọn Nhà / Cơ quan / điểm gần đây.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
    }

    private func destinationCard(_ destination: MKMapItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "mappin.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text(destination.name ?? "Đích đến")
                        .font(.title3.weight(.bold))
                    if let address = destinationAddress {
                        Text(address)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            TransportPicker(selection: $nav.transport)
            Button("Bắt đầu") {
                begin()
            }
            .buttonStyle(PrimaryBigButtonStyle())
            saveMenu
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
    }

    private var destinationAddress: String? {
        if let place = nav.selectedPlace, !place.address.isEmpty {
            return place.address
        }
        if let title = nav.destination?.placemark.title, !title.isEmpty {
            return title
        }
        return nil
    }

    private var saveMenu: some View {
        Menu {
            Button {
                if let place = currentDestinationPlace() {
                    places.setHome(place)
                }
            } label: {
                Label("Đặt làm Nhà", systemImage: "house")
            }
            Button {
                if let place = currentDestinationPlace() {
                    places.setWork(place)
                }
            } label: {
                Label("Đặt làm Cơ quan", systemImage: "briefcase")
            }
            if places.home != nil {
                Button(role: .destructive) {
                    places.setHome(nil)
                } label: {
                    Label("Xoá Nhà", systemImage: "trash")
                }
            }
            if places.work != nil {
                Button(role: .destructive) {
                    places.setWork(nil)
                } label: {
                    Label("Xoá Cơ quan", systemImage: "trash")
                }
            }
        } label: {
            Label("Lưu vào Nhà / Cơ quan", systemImage: "bookmark")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(.primary)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func currentDestinationPlace() -> SavedPlace? {
        if let place = nav.selectedPlace {
            return place
        }
        guard let destination = nav.destination else { return nil }
        return SavedPlace(mapItem: destination)
    }

    private func selectSaved(_ place: SavedPlace) {
        resolveError = nil
        searchFocused = false
        nav.selectPlace(place)
    }

    private func begin() {
        if let place = currentDestinationPlace(),
           place.id != places.home?.id,
           place.id != places.work?.id {
            places.addRecent(place)
        }
        if AppSettings.bandEnabled, !tester.authorized && !tester.permissionDenied {
            tester.requestAuthorization()
        }
        searchFocused = false
        nav.start(simulate: false)
    }

    private func resolveFirstSuggestion() {
        if let first = completer.suggestions.first {
            resolve(first)
        } else if hasQuery {
            resolveFreeText()
        }
    }

    private func resolve(_ suggestion: MKLocalSearchCompletion) {
        guard !resolving else { return }
        resolving = true
        resolveError = nil
        Task { @MainActor in
            do {
                let place = try await completer.resolve(suggestion)
                nav.selectPlace(place)
                completer.clear()
                searchFocused = false
            } catch {
                resolveError = errorMessage(for: error)
            }
            resolving = false
        }
    }

    private func resolveFreeText() {
        guard !resolving else { return }
        let text = completer.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        resolving = true
        resolveError = nil
        Task { @MainActor in
            do {
                let place = try await completer.search(text)
                nav.selectPlace(place)
                completer.clear()
                searchFocused = false
            } catch {
                resolveError = errorMessage(for: error)
            }
            resolving = false
        }
    }

    private func errorMessage(for error: Error) -> String {
        if let resolveError = error as? SearchCompleter.ResolveError {
            return resolveError.localizedDescription
        }
        return "Không lấy được địa điểm. Kiểm tra mạng rồi thử lại."
    }
}

private struct SuggestionRow: View {
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SavedPlaceChip: View {
    let title: String
    let subtitle: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.headline)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: 220, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
