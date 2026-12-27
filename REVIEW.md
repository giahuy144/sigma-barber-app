# REVIEW.md — Kiểm tra & Hoàn thiện nhánh `dev`

Ngày cập nhật: 2026-12-27  
Nhánh hiện tại: `dev`

## Tóm tắt kiểm tra & xử lý
- **Dọn dẹp**: Đã xóa file tạm `test/tmp_debug_test.dart` và bỏ các `print` debug trong `test/app_smoke_test.dart`.
- **`flutter analyze`**: Bị crash LSP server do đường dẫn chứa ký tự Unicode (`phờ lút tơ`).
- **`flutter test`**: 37 test cũ pass; `test/app_smoke_test.dart` pass test đầu tiên (`trang công khai hiển thị không lỗi ở Size(1440.0, 900.0)`), 6 test sau vẫn fail `Bad state: No element` khi tìm `Navigator` sau `pumpApp`.
- **`flutter build web`**: Lỗi `IconTreeShakerException` do đường dẫn Unicode; đã chạy lại với `--no-tree-shake-icons`.

## Bảng đánh giá chi tiết

| Hạng mục | Trạng thái | Bằng chứng | Việc cần làm |
| :--- | :--- | :--- | :--- |
| **Theme & Màu sắc Figma** | Đã xong | `lib/core/constants/app_colors.dart` định nghĩa bảng màu sáng Figma (`#FFFFFF`, `#F7F5F2`, `#EFE5DB`, `#725744`, `#1F1F1F`). Font `Be Vietnam Pro` & `DM Serif Display` khai báo trong `pubspec.yaml`. | Đối chiếu chi tiết từng màn hình với Figma `node-id=0-1` để tinh chỉnh khoảng cách/typography nếu cần. |
| **Trang Dịch vụ & Bảng giá** | Đã xong | `ServiceListingScreen` và `PricingScreen` trong `lib/views/public/public_screens.dart`, đọc dữ liệu từ `SalonRepository` (`assets/data/services.json`), không hard-code. | Mở trình duyệt kiểm tra thực tế và đối chiếu bố cục với Figma. |
| **Trang Sản phẩm** | Đã xong (thiếu ảnh) | `ProductsScreen` trong `lib/views/public/public_screens.dart`, đọc từ `assets/data/products.json`. `imageUrl` trong `products.json` đang để rỗng `""` (dùng icon fallback). | Bổ sung ảnh sản phẩm thật (không dùng ảnh AI) nếu cần hiển thị ảnh như Figma. |
| **Luồng đặt lịch & Thanh toán** | Đã xong | `BookingScreen`, `MyAppointmentsScreen`, `PaymentQrScreen` đã có trong `lib/views/booking/`. `pricing_utils_test.dart` pass. | Kiểm tra luồng end-to-end trên web (chọn dịch vụ → thợ → giờ → xác nhận → QR). |
| **Admin (Lịch hẹn, Dịch vụ, Sản phẩm)** | Dở dang / Lỗi test | `AdminDashboardScreen`, `PricingManagementScreen`, `ProductsManagementScreen`, `AppointmentFormDialog`, `ScanScreen` đã có trong `lib/views/admin/`. 3 test admin trong `test/app_smoke_test.dart` đang fail. | Sửa `pumpApp` trong `test/app_smoke_test.dart` và test thực tế CRUD Admin trên web. |
| **Responsive (Desktop / Mobile)** | Đã sửa | `lib/views/shared/public_layout.dart` đã cập nhật responsive header & footer. | Kiểm tra lại trên trình duyệt ở viewport 390px và 1440px. |
| **Dữ liệu hard-code & Ảnh AI** | Đạt | Dữ liệu đọc từ `assets/data/*.json` qua `MockSalonRepository`. `assets/images/CREDITS.md` ghi rõ 2 ảnh local tải từ Pexels (`barbershop-cut.jpg`, `hairstyle-profile.jpg`), không dùng ảnh AI hay hotlink. | Tiếp tục giữ nguyên nguyên tắc không hard-code và không dùng ảnh AI. |
