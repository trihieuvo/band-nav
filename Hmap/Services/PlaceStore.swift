import Foundation
import Combine
import CoreLocation

@MainActor
final class PlaceStore: ObservableObject {
    static let shared = PlaceStore()

    @Published private(set) var home: SavedPlace?
    @Published private(set) var work: SavedPlace?
    @Published private(set) var recents: [SavedPlace] = []

    private let defaults: UserDefaults

    private enum Key {
        static let home = "hmap.saved.home"
        static let work = "hmap.saved.work"
        static let recents = "hmap.saved.recents"
        static let pendingTrip = "hmap.pendingTrip"
    }

    private static let maxRecents = 5
    private static let duplicateRadius = 30.0
    private static let pendingMaxAge: TimeInterval = 6 * 60 * 60

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.home = Self.load(SavedPlace.self, from: defaults, key: Key.home)
        self.work = Self.load(SavedPlace.self, from: defaults, key: Key.work)
        self.recents = Self.load([SavedPlace].self, from: defaults, key: Key.recents) ?? []
    }

    func setHome(_ p: SavedPlace?) {
        home = p
        save(p, key: Key.home)
    }

    func setWork(_ p: SavedPlace?) {
        work = p
        save(p, key: Key.work)
    }

    func addRecent(_ p: SavedPlace) {
        recents.removeAll { $0.id == p.id || distance($0, p) < Self.duplicateRadius }
        recents.insert(p, at: 0)
        if recents.count > Self.maxRecents {
            recents.removeSubrange(Self.maxRecents...)
        }
        save(recents, key: Key.recents)
    }

    func clearRecents() {
        recents = []
        defaults.removeObject(forKey: Key.recents)
    }

    func savePendingTrip(_ t: PendingTrip) {
        save(t, key: Key.pendingTrip)
    }

    func clearPendingTrip() {
        defaults.removeObject(forKey: Key.pendingTrip)
    }

    /// Trả về chuyến đang dở nếu còn trong 6 giờ; quá hạn trả về nil và xoá.
    func pendingTrip(now: Date = Date()) -> PendingTrip? {
        guard let trip = Self.load(PendingTrip.self, from: defaults, key: Key.pendingTrip) else {
            return nil
        }
        guard now.timeIntervalSince(trip.date) <= Self.pendingMaxAge else {
            clearPendingTrip()
            return nil
        }
        return trip
    }

    // MARK: - Lưu trữ

    private func save<T: Encodable>(_ value: T?, key: String) {
        guard let value else {
            defaults.removeObject(forKey: key)
            return
        }
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: key)
        } catch {
            print("PlaceStore: lỗi lưu \(key): \(error)")
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, from defaults: UserDefaults, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func distance(_ a: SavedPlace, _ b: SavedPlace) -> Double {
        let la = CLLocation(latitude: a.latitude, longitude: a.longitude)
        let lb = CLLocation(latitude: b.latitude, longitude: b.longitude)
        return la.distance(from: lb)
    }
}
