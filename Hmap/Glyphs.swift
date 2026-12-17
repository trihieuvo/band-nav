import Foundation

struct Glyph: Identifiable {
    let symbol: String
    let name: String
    var id: String { symbol }
}

enum Glyphs {
    /// Đã xác nhận band vẽ được (khối mũi tên cơ bản U+2190–2197).
    static let confirmed: [Glyph] = [
        Glyph(symbol: "←", name: "Trái"),
        Glyph(symbol: "→", name: "Phải"),
        Glyph(symbol: "↑", name: "Thẳng"),
        Glyph(symbol: "↓", name: "Xuống / quay đầu"),
        Glyph(symbol: "↖", name: "Chếch trái"),
        Glyph(symbol: "↗", name: "Chếch phải"),
    ]

    /// Ứng viên vòng 2: cùng khối, bộ ký tự Trung Quốc phổ biến, ASCII và hình học đơn giản.
    static let candidates: [Glyph] = [
        Glyph(symbol: "↘", name: "Chéo phải dưới"),
        Glyph(symbol: "↙", name: "Chéo trái dưới"),
        Glyph(symbol: "↔", name: "Hai chiều ngang"),
        Glyph(symbol: "↕", name: "Hai chiều dọc"),
        Glyph(symbol: "⇒", name: "Kéo theo phải"),
        Glyph(symbol: "⇐", name: "Kéo theo trái"),
        Glyph(symbol: "⇑", name: "Kéo theo lên"),
        Glyph(symbol: "⇓", name: "Kéo theo xuống"),
        Glyph(symbol: "⟵", name: "Dài trái"),
        Glyph(symbol: "⟶", name: "Dài phải"),
        Glyph(symbol: "↺", name: "Xoay ngược chiều"),
        Glyph(symbol: "↻", name: "Xoay cùng chiều"),
        Glyph(symbol: "➜", name: "Mũi tên đậm phải"),
        Glyph(symbol: "➔", name: "Mũi tên mảnh phải"),
        Glyph(symbol: "⤴", name: "Cong lên"),
        Glyph(symbol: "⤵", name: "Cong xuống"),
        Glyph(symbol: "△", name: "Tam giác rỗng lên"),
        Glyph(symbol: "▽", name: "Tam giác rỗng xuống"),
        Glyph(symbol: "◁", name: "Tam giác rỗng trái"),
        Glyph(symbol: "▷", name: "Tam giác rỗng phải"),
        Glyph(symbol: "‹", name: "Nháy đơn trái"),
        Glyph(symbol: "›", name: "Nháy đơn phải"),
        Glyph(symbol: "«", name: "Nháy kép trái"),
        Glyph(symbol: "»", name: "Nháy kép phải"),
        Glyph(symbol: "<", name: "ASCII trái"),
        Glyph(symbol: ">", name: "ASCII phải"),
        Glyph(symbol: "^", name: "ASCII lên"),
        Glyph(symbol: "∧", name: "Và (lên)"),
        Glyph(symbol: "∨", name: "Hoặc (xuống)"),
        Glyph(symbol: "○", name: "Vòng tròn rỗng"),
        Glyph(symbol: "●", name: "Chấm đặc"),
        Glyph(symbol: "◎", name: "Vòng xuyến"),
        Glyph(symbol: "★", name: "Sao (đích đến)"),
        Glyph(symbol: "✓", name: "Dấu tích"),
    ]

    static var all: [Glyph] { confirmed + candidates }
}
