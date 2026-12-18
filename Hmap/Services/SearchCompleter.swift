import Foundation
import Combine
import CoreLocation
import MapKit

@MainActor
final class SearchCompleter: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    /// Gán giá trị là cập nhật gợi ý.
    @Published var query: String = "" {
        didSet {
            guard query != oldValue else { return }
            updateQuery()
        }
    }
    @Published private(set) var suggestions: [MKLocalSearchCompletion] = []
    @Published var errorMessage: String?

    private let completer = MKLocalSearchCompleter()
    private var region: MKCoordinateRegion?

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest, .query]
    }

    /// Chỉ ưu tiên vùng xung quanh, không giới hạn cứng kết quả.
    func setRegion(around c: CLLocationCoordinate2D) {
        let region = MKCoordinateRegion(
            center: c,
            latitudinalMeters: 50_000,
            longitudinalMeters: 50_000
        )
        self.region = region
        completer.region = region
    }

    func resolve(_ completion: MKLocalSearchCompletion) async throws -> SavedPlace {
        let request = MKLocalSearch.Request(completion: completion)
        if let region {
            request.region = region
        }
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { throw ResolveError.noResult }
        return SavedPlace(
            mapItem: item,
            fallbackName: completion.title,
            fallbackAddress: completion.subtitle
        )
    }

    /// Tìm trực tiếp khi chưa có gợi ý (bấm Search / Enter).
    func search(_ text: String) async throws -> SavedPlace {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ResolveError.noResult }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        if let region {
            request.region = region
        }
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { throw ResolveError.noResult }
        return SavedPlace(mapItem: item, fallbackName: trimmed)
    }

    func clear() {
        completer.cancel()
        if !query.isEmpty { query = "" }
        suggestions = []
        errorMessage = nil
    }

    private func updateQuery() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // Xoá gợi ý cũ ngay khi từ khoá đổi để không hiện kết quả lỗi thời.
        suggestions = []
        errorMessage = nil
        if text.isEmpty {
            completer.cancel()
            return
        }
        completer.queryFragment = text
    }

    private func currentTrimmedQuery() -> String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    enum ResolveError: LocalizedError {
        case noResult

        var errorDescription: String? { "Không tìm thấy địa điểm" }
    }

    static let searchFailureMessage = "Không tải được gợi ý địa điểm. Kiểm tra mạng rồi thử lại."

    // MARK: - MKLocalSearchCompleterDelegate

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        let fragment = completer.queryFragment
        Task { @MainActor [weak self] in
            guard let self else { return }
            let current = self.currentTrimmedQuery()
            guard !current.isEmpty, current == fragment else { return }
            self.suggestions = results
            self.errorMessage = nil
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        let fragment = completer.queryFragment
        Task { @MainActor [weak self] in
            guard let self else { return }
            let current = self.currentTrimmedQuery()
            guard !current.isEmpty, current == fragment else { return }
            self.suggestions = []
            self.errorMessage = Self.searchFailureMessage
        }
    }
}
