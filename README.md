# Hmap

App iOS dẫn đường xe máy, báo rẽ sang Huawei Band 9 bằng thông báo cục bộ (ANCS qua Huawei Health).

- Chọn đích (gợi ý khi gõ, nhấn giữ bản đồ, Nhà/Cơ quan/gần đây) → xem trước tuyến → đang đi.
- Cài đặt: tránh cao tốc/thu phí, mốc báo theo tốc độ, giọng nói, chế độ tối, chẩn đoán quyền.
- Cài đặt › Nâng cao: mô phỏng, nhật ký, phòng thử Band 9.

Cần bật thông báo của Hmap trong Huawei Health (Thông báo › cho phép Hmap), và Background App Refresh cho Huawei Health.
MapKit không có chế độ xe máy: hãy xem tuyến trước khi đi. Đặc tả: [docs/PLAN_V2.md](docs/PLAN_V2.md).

## Kết quả thử

Xem [docs/KY_TU_BAND9.md](docs/KY_TU_BAND9.md): danh sách ký tự band hiển thị được, ánh xạ hướng rẽ, và kết quả các phép thử.

## Build

GitHub Actions (`.github/workflows/build-ios.yml`) dựng `Hmap.ipa` không ký trên macOS. Tải artifact **Hmap-ipa**, rồi cài bằng SideStore (nó ký bằng Apple ID của bạn).

Project Xcode sinh từ `project.yml` bằng XcodeGen, nên không commit `.xcodeproj`.
