# Ký tự Huawei Band 9 hiển thị được

Kết quả thử thật trên Huawei Band 9 (qua iPhone, Huawei Health, ANCS), ngày 2026-12-18.
Thử bằng app Hmap (nút ký tự trong mục "1. Ký tự band vẽ được").

## Dùng được

| Nhóm | Ký tự |
|---|---|
| Mũi tên cơ bản (U+2190–2199) | `← → ↑ ↓ ↖ ↗ ↘ ↙ ↔` |
| Mũi tên kéo theo | `⇒` |
| Tam giác rỗng | `△ ▽ ◁ ▷` |
| Dấu nháy | `‹ › « »` |
| ASCII và toán học | `< > ^ ∧ ∨` |
| Hình tròn và sao | `○ ● ◎ ★` |

`↕` không bị đánh dấu lỗi, nhưng iPhone vẽ nó thành emoji màu, nên chưa chắc band hiện đúng. Cần thử lại trước khi dùng.

## Không dùng được (band hiện ô vuông hoặc trống)

- Mũi tên kéo theo khác: `⇐ ⇑ ⇓`
- Mũi tên dài: `⟵ ⟶`
- Mũi tên xoay: `↺ ↻`
- Mũi tên đậm và cong: `➜ ➔ ⤴ ⤵`
- Dấu tích: `✓`
- Đã thử ở vòng 1 và không hiện: `↰ ↱ ↲ ↳ ↶ ↷ ⇦ ⇨ ⇧ ▲ ◀ ▶`
- Mọi emoji: `⬅️ ➡️ ⬆️ ⬇️ ↩️ ↪️ ⤴️ ⤵️ 🔄 🏁`

Quy luật suy ra (chưa kiểm chứng với font thật): band có khối mũi tên cơ bản U+2190–2199, các tam giác rỗng, và ký tự phổ biến của bộ chữ Trung Quốc. Không có emoji, tam giác đặc, hay mũi tên góc vuông.

## Ánh xạ dùng cho dẫn đường

| Hướng dẫn | Ký tự |
|---|---|
| Đi thẳng | ↑ |
| Rẽ trái | ← |
| Rẽ phải | → |
| Chếch trái | ↖ |
| Chếch phải | ↗ |
| Rẽ gắt trái | ↙ |
| Rẽ gắt phải | ↘ |
| Vòng xuyến | ◎ |
| Đến nơi | ★ |
| Quay đầu | ↓ kèm chữ "Quay đầu" (tiêu đề dạng "↓ Quay đầu 80 m", vì ↓ một mình dễ nhầm với xuống/lùi) |

## Kết quả các phép thử khác

- **Phép thử 2 (cùng identifier):** không thay chữ cũ. Mỗi lần gửi band rung và hiện thông báo mới. Vì vậy chống spam bằng mốc khoảng cách và khoảng chờ tối thiểu, không dựa vào việc ghi đè.
- **Phép thử 3 (iPhone khoá):** band nhận được.
- **Phép thử 4 (chạy nền khi di chuyển):** chưa thử. Trong LiveContainer có thể không giữ nền được.
- **LiveContainer:** cần bật "Fix Local Notifications" cho Hmap, và bật thông báo của LiveContainer trong Cài đặt iOS và Huawei Health.
