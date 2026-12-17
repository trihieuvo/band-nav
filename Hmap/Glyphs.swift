import Foundation

struct Glyph: Identifiable {
    let id = UUID()
    let symbol: String
    let name: String
}

enum Glyphs {
    /// Ký tự Unicode đơn giản (chữ), dễ được font của band hỗ trợ.
    static let plain: [Glyph] = [
        Glyph(symbol: "←", name: "Mũi tên trái"),
        Glyph(symbol: "→", name: "Mũi tên phải"),
        Glyph(symbol: "↑", name: "Mũi tên lên"),
        Glyph(symbol: "↓", name: "Mũi tên xuống"),
        Glyph(symbol: "↖", name: "Chéo trái trên"),
        Glyph(symbol: "↗", name: "Chéo phải trên"),
        Glyph(symbol: "↰", name: "Rẽ trái (lên rồi trái)"),
        Glyph(symbol: "↱", name: "Rẽ phải (lên rồi phải)"),
        Glyph(symbol: "↲", name: "Xuống rồi trái"),
        Glyph(symbol: "↳", name: "Xuống rồi phải"),
        Glyph(symbol: "↶", name: "Quay đầu trái"),
        Glyph(symbol: "↷", name: "Quay đầu phải"),
        Glyph(symbol: "⇦", name: "Mũi tên rỗng trái"),
        Glyph(symbol: "⇨", name: "Mũi tên rỗng phải"),
        Glyph(symbol: "⇧", name: "Mũi tên rỗng lên"),
        Glyph(symbol: "▲", name: "Tam giác lên"),
        Glyph(symbol: "◀", name: "Tam giác trái"),
        Glyph(symbol: "▶", name: "Tam giác phải"),
    ]

    /// Emoji mũi tên (có thể hiện màu, hoặc ô vuông nếu band không có font).
    static let emoji: [Glyph] = [
        Glyph(symbol: "⬅️", name: "Emoji trái"),
        Glyph(symbol: "➡️", name: "Emoji phải"),
        Glyph(symbol: "⬆️", name: "Emoji lên"),
        Glyph(symbol: "⬇️", name: "Emoji xuống"),
        Glyph(symbol: "↩️", name: "Emoji quay trái"),
        Glyph(symbol: "↪️", name: "Emoji quay phải"),
        Glyph(symbol: "⤴️", name: "Emoji cong lên"),
        Glyph(symbol: "⤵️", name: "Emoji cong xuống"),
        Glyph(symbol: "🔄", name: "Vòng xuyến / quay đầu"),
        Glyph(symbol: "🏁", name: "Đã đến nơi"),
    ]

    static var all: [Glyph] { plain + emoji }
}
