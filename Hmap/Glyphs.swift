import Foundation

struct Glyph: Identifiable {
    let symbol: String
    let name: String
    var id: String { symbol }
}

enum Glyphs {
    /// Đã xác nhận band vẽ được (theo docs/KY_TU_BAND9.md).
    static let confirmed: [Glyph] = [
        Glyph(symbol: "←", name: "Trái"),
        Glyph(symbol: "→", name: "Phải"),
        Glyph(symbol: "↑", name: "Thẳng"),
        Glyph(symbol: "↓", name: "Xuống / quay đầu"),
        Glyph(symbol: "↖", name: "Chếch trái"),
        Glyph(symbol: "↗", name: "Chếch phải"),
        Glyph(symbol: "↘", name: "Chéo phải dưới"),
        Glyph(symbol: "↙", name: "Chéo trái dưới"),
        Glyph(symbol: "↔", name: "Hai chiều ngang"),
        Glyph(symbol: "⇒", name: "Kéo theo phải"),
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
    ]

    /// Chưa xác nhận chắc chắn: `↕` chưa bị đánh dấu lỗi nhưng iPhone vẽ thành emoji.
    static let candidates: [Glyph] = [
        Glyph(symbol: "↕", name: "Hai chiều dọc (chưa chắc)"),
    ]

    /// Đã thử và band không vẽ được: giữ lại để tra cứu, không gửi thử nữa.
    static let failed: [Glyph] = [
        Glyph(symbol: "⇐", name: "Kéo theo trái (lỗi)"),
        Glyph(symbol: "⇑", name: "Kéo theo lên (lỗi)"),
        Glyph(symbol: "⇓", name: "Kéo theo xuống (lỗi)"),
        Glyph(symbol: "⟵", name: "Dài trái (lỗi)"),
        Glyph(symbol: "⟶", name: "Dài phải (lỗi)"),
        Glyph(symbol: "↺", name: "Xoay ngược chiều (lỗi)"),
        Glyph(symbol: "↻", name: "Xoay cùng chiều (lỗi)"),
        Glyph(symbol: "➜", name: "Mũi tên đậm phải (lỗi)"),
        Glyph(symbol: "➔", name: "Mũi tên mảnh phải (lỗi)"),
        Glyph(symbol: "⤴", name: "Cong lên (lỗi)"),
        Glyph(symbol: "⤵", name: "Cong xuống (lỗi)"),
        Glyph(symbol: "✓", name: "Dấu tích (lỗi)"),
        Glyph(symbol: "↰", name: "Rẽ trái lên (lỗi vòng 1)"),
        Glyph(symbol: "↱", name: "Rẽ phải lên (lỗi vòng 1)"),
        Glyph(symbol: "↲", name: "Rẽ trái xuống (lỗi vòng 1)"),
        Glyph(symbol: "↳", name: "Rẽ phải xuống (lỗi vòng 1)"),
        Glyph(symbol: "↶", name: "Xoay trái (lỗi vòng 1)"),
        Glyph(symbol: "↷", name: "Xoay phải (lỗi vòng 1)"),
        Glyph(symbol: "⇦", name: "Mũi tên trắng trái (lỗi vòng 1)"),
        Glyph(symbol: "⇨", name: "Mũi tên trắng phải (lỗi vòng 1)"),
        Glyph(symbol: "⇧", name: "Mũi tên trắng lên (lỗi vòng 1)"),
        Glyph(symbol: "▲", name: "Tam giác đặc lên (lỗi vòng 1)"),
        Glyph(symbol: "◀", name: "Tam giác đặc trái (lỗi vòng 1)"),
        Glyph(symbol: "▶", name: "Tam giác đặc phải (lỗi vòng 1)"),
    ]

    static var all: [Glyph] { confirmed + candidates }
}
