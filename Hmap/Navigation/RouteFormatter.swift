import Foundation

/// Định dạng tiêu đề/nội dung thông báo, rút gọn tên đường và câu "Sau đó".
/// Chỉ dùng ký tự band 9 vẽ được cho mũi tên/hình (xem docs/KY_TU_BAND9.md), không emoji.
enum RouteFormatter {
    static let thenThreshold = 150.0

    static func turnTitle(maneuver: Maneuver, distance: Double) -> String {
        let d = Geo.format(distance)
        switch maneuver {
        case .uTurn:
            return "\(maneuver.glyph) Quay đầu \(d)"
        case .arrive:
            return "\(maneuver.glyph) \(d)"
        default:
            return "\(maneuver.glyph) \(d)"
        }
    }

    /// Thay các ký tự MapKit hay trả về mà band/ASCII không vẽ được.
    static func asciiText(_ text: String) -> String {
        var result = text
        let replacements: [(String, String)] = [
            ("–", "-"),
            ("—", "-"),
            ("•", "-"),
            ("…", "...")
        ]
        for (from, to) in replacements {
            result = result.replacingOccurrences(of: from, with: to)
        }
        return result
    }

    /// Rút gọn tên đường/loại đường trong câu chỉ dẫn.
    static func abbreviateStreet(_ text: String) -> String {
        let trimmed = asciiText(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let words = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" }).map { String($0) }
        let twoWord: [String: String] = [
            "đại lộ": "ĐL.",
            "quốc lộ": "QL.",
            "tỉnh lộ": "TL.",
            "huyện lộ": "HL.",
            "xa lộ": "XL.",
            "thành phố": "TP.",
            "thị trấn": "TT."
        ]
        let oneWord: [String: String] = [
            "đường": "Đ.",
            "phố": "P.",
            "phường": "P.",
            "quận": "Q.",
            "huyện": "H.",
            "xã": "X.",
            "street": "St.",
            "road": "Rd.",
            "avenue": "Ave.",
            "boulevard": "Blvd.",
            "highway": "Hwy.",
            "lane": "Ln.",
            "drive": "Dr."
        ]
        var out: [String] = []
        var i = 0
        while i < words.count {
            let lower = words[i].lowercased()
            if i + 1 < words.count {
                let pair = lower + " " + words[i + 1].lowercased()
                if let short = twoWord[pair] {
                    out.append(short)
                    i += 2
                    continue
                }
            }
            if let short = oneWord[lower] {
                out.append(short)
            } else {
                out.append(words[i])
            }
            i += 1
        }
        return out.joined(separator: " ")
    }

    /// Dòng "Sau đó: ← …" cho lần rẽ kế tiếp gần hơn 150 m.
    static func thenLine(maneuver: Maneuver, text: String) -> String {
        var body = abbreviateStreet(text)
        if body.isEmpty { body = maneuver.fallbackText }
        if maneuver == .uTurn, !body.lowercased().contains("quay") {
            body = "Quay đầu \(body)"
        }
        return "Sau đó: \(maneuver.glyph) \(body)"
    }

    static func notificationBody(instruction: String, then: String) -> String {
        let main = abbreviateStreet(instruction)
        let thenTrimmed = then.trimmingCharacters(in: .whitespacesAndNewlines)
        if main.isEmpty { return thenTrimmed }
        if thenTrimmed.isEmpty { return main }
        return "\(main)\n\(thenTrimmed)"
    }

    /// Tóm tắt an toàn cho nội dung thông báo (không dùng ký tự ngoài danh sách band vẽ được).
    static func notificationSummary(distance: Double, expectedTravelTime: TimeInterval, hasHighways: Bool = false) -> String {
        var s = "\(Geo.format(distance)), \(formatDuration(expectedTravelTime))"
        if hasHighways { s += ", có cao tốc" }
        return s
    }

    static func summary(distance: Double, expectedTravelTime: TimeInterval, legs: Int, hasHighways: Bool) -> String {
        var s = "\(Geo.format(distance)) · \(formatDuration(expectedTravelTime)) · \(legs) đoạn"
        if hasHighways { s += " · có cao tốc" }
        return s
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total == 0 { return "0 phút" }
        if total < 60 { return "< 1 phút" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) phút" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) giờ" : "\(hours) giờ \(rest) phút"
    }

    static func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func spokenDistance(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f ki-lô-mét", meters / 1000).replacingOccurrences(of: ".", with: ",")
        }
        let rounded = meters >= 200 ? Int((meters / 50).rounded()) * 50 : Int((meters / 10).rounded()) * 10
        return "\(max(rounded, 10)) mét"
    }

    static func speechText(maneuver: Maneuver, distance: Double, instruction: String) -> String {
        let detail = asciiText(instruction).trimmingCharacters(in: .whitespacesAndNewlines)
        if maneuver == .arrive {
            return "Còn \(spokenDistance(distance)) nữa đến nơi."
        }
        let dist = spokenDistance(distance)
        let base: String
        if maneuver == .uTurn {
            base = "Quay đầu sau \(dist)"
        } else {
            base = "\(maneuver.fallbackText) sau \(dist)"
        }
        if detail.isEmpty { return "\(base)." }
        if maneuver == .uTurn, detail.lowercased().contains("quay") { return "\(base)." }
        return "\(base). \(detail)."
    }
}
