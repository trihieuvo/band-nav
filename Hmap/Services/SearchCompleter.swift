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

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest, .query]
    }

    /// Chỉ ưu tiên vùng xung quanh, không giới hạn cứng kết quả.
    func setRegion(around c: CLLocationCoordinate2D) {
        completer.region = MKCoordinateRegion(
            center: c,
            latitudinalMeters: 50_000,
            longitudinalMeters: 50_000
        )
    }

    func resolve(_ completion: MKLocalSearchCompletion) async throws -> SavedPlace {
        let request = MKLocalSearch.Request(completion: completion)
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { throw ResolveError.noResult }
        return SavedPlace(
            mapItem: item,
            fallbackName: completion.title,
            fallbackAddress: completion.subtitle
        )
    }

    func clear() {
        completer.cancel()
        if !query.isEmpty { query = "" }
        suggestions = []
        errorMessage = nil
    }

    private func updateQuery() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            completer.cancel()
            suggestions = []
            errorMessage = nil
            return
        }
        completer.queryFragment = text
    }

    enum ResolveError: LocalizedError {
        case noResult

        var errorDescription: String? { "Không tìm thấy địa điểm" }
    }

    // MARK: - MKLocalSearchCompleterDelegate

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.suggestions = results
            self.errorMessage = nil
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [weak self] in
            self?.errorMessage = message
        }
    }
}
