# Hmap

Bản thử nghiệm đường truyền thông báo sang Huawei Band 9 (iOS trước).

App gửi thông báo cục bộ, iOS chuyển sang band qua ANCS và Huawei Health. Bốn phép thử:

1. Ký tự mũi tên nào band vẽ được (chữ, emoji, hay ô vuông).
2. Cùng `identifier` có thay chữ cũ trên band không, hay phải xoá rồi gửi mới.
3. Band nhận được khi iPhone khoá (chọn "Gửi sau" 10–60 giây rồi khoá máy).
4. Chạy nền 15–20 phút khi di chuyển (giữ app bằng cập nhật vị trí).

Cần bật thông báo của Hmap trong Huawei Health (Thông báo › cho phép Hmap), và Background App Refresh cho Huawei Health.

## Kết quả thử

Xem [docs/KY_TU_BAND9.md](docs/KY_TU_BAND9.md): danh sách ký tự band hiển thị được, ánh xạ hướng rẽ, và kết quả các phép thử.

## Build

GitHub Actions (`.github/workflows/build-ios.yml`) dựng `Hmap.ipa` không ký trên macOS. Tải artifact **Hmap-ipa**, rồi cài bằng SideStore (nó ký bằng Apple ID của bạn).

Project Xcode sinh từ `project.yml` bằng XcodeGen, nên không commit `.xcodeproj`.
