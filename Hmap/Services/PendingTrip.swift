import Foundation

/// Chuyến đi đang dở được lưu để hỏi tiếp tục khi app bị kill giữa chừng.
struct PendingTrip: Codable {
    var place: SavedPlace
    /// `Transport.rawValue`
    var transport: String
    var date: Date

    init(place: SavedPlace, transport: String, date: Date = Date()) {
        self.place = place
        self.transport = transport
        self.date = date
    }

    init(place: SavedPlace, transport: Transport, date: Date = Date()) {
        self.place = place
        self.transport = transport.rawValue
        self.date = date
    }
}
