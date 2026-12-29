# REVIEW.md — Đánh giá hiện trạng dự án

Ngày cập nhật: 2026-12-29  
Môi trường: `Flutter 3.50.3` / `Dart 3.14.3`  
Firebase project: `sigma-barbie` (Web)

## Tổng kết kiểm tra tự động
- **`flutter analyze`**: `No issues found!`
- **`flutter test`**: **42/42 pass** (đã sửa lỗi cache `rootBundle` giữa các test trong `test/app_smoke_test.dart` bằng `setUp(() => rootBundle.clear())`).
- **`flutter build web`**: **PASS** (`build/web`, Wasm dry run succeeded, font tree-shaking hoạt động bình thường).

## Các hạng mục đã hoàn thành / vừa sửa

| Hạng mục | Trạng thái | Chi tiết |
| :--- | :--- | :--- |
| **Kết nối Firebase (4/4 repository)** | Đã xong | `lib/main.dart` đã chuyển toàn bộ sang `FirebaseAuthRepository`, `FirebaseSalonRepository`, `FirebaseBookingRepository`, `FirebaseAppointmentRepository`. Chế độ Emulator điều khiển qua `--dart-define=USE_EMULATOR=true` (chỉ trong `kIsWeb && kDebugMode`). |
| **Firestore Security Rules** | Đã viết (cần deploy) | `firestore.rules` thêm helper `isAdmin()` kiểm tra `admins/<uid>`; chỉ Admin được ghi catalog (`services`, `products`, `hairstyles`, `barbers`, `timeSlots`, `shop`); bổ sung rule cho `appointments` và `slots`. |
| **Route & Phân quyền Admin** | Đã sửa | `/admin` đã trỏ đúng vào `AdminDashboardScreen`. `LoginScreen` điều hướng `auth.isAdmin ? '/admin' : '/'` (hoặc quay lại `redirectRoute`). Thanh menu khách ẩn mục `Quản trị` với user không phải Admin. |
| **Đăng nhập / Đăng ký / Hồ sơ** | Đã cải thiện | Thêm ẩn/hiện mật khẩu, hộp lỗi inline, chuẩn hóa SĐT, chuyển tiếp `redirectRoute` từ `/booking` & `/payment-qr`, sửa `FirebaseAuthRepository.updateProfile()` dùng `SetOptions(merge: true)`. |
| **Script seed & bảo mật Git** | Đã đồng bộ | `seed/seed.js` đọc trực tiếp `assets/data/*.json` và ghi đúng schema (`shop/info`, `shop/homeImages`, `timeSlots`, `products`). Script Emulator chuyển sang `Bearer owner`. Đã chặn `seed/serviceAccountKey.json` & `seed/node_modules/` trong `.gitignore`. |
| **MockRepository** | Đã sửa | Sửa lỗi null-check `_shopInfo!` khi đọc `sigma_home_images` và lưu đúng `timeSlot` cho từng slot liên tiếp trong `MockBookingRepository`. |
| **Smoke & Unit Test** | Pass 42/42 | Toàn bộ test trong `test/` đều xanh. |

## Các việc còn thiếu / cần xử lý tiếp

| Ưu tiên | Hạng mục | Vị trí / Mô tả |
| :--- | :--- | :--- |
| **Cao** | **Luồng đặt lịch → đơn chờ xác nhận bên Admin** | `lib/views/booking/booking_screen.dart` hiện gọi `createHold()` (`awaiting_payment`) rồi về `'/'`, chưa điều hướng `/payment-qr` hoặc gọi `confirmTransfer()`. Vì `AdminViewModel` ẩn đơn `awaiting_payment` nên đơn mới chưa hiện bên Admin. |
| **Cao** | **Nút thanh toán lại cho đơn `awaiting_payment`** | `lib/views/booking/my_appointments_screen.dart` chưa có nút mở lại `/payment-qr`. |
| **Cao** | **Deploy `firestore.rules` lên `sigma-barbie`** | Chạy `firebase deploy --only firestore:rules --project sigma-barbie` để tránh lỗi `PERMISSION_DENIED` khi dùng chung Firestore. |
| **Trung bình** | **Đồng bộ thanh menu trên `/admin`** | `AdminDashboardScreen` chưa dùng `PublicLayout`, thiếu lối trực tiếp sang **Thợ cắt tóc**, **Kiểu tóc**, **Ảnh trang chủ**. |
| **Trung bình** | **Khôi phục phiên khi F5 trên Web** | Các route cần đăng nhập (`/booking`, `/admin`, `/payment-qr`) kiểm tra `auth.user == null` trước khi `loadSession()` hoàn tất nên có thể đẩy nhầm về `/login`. |
| **Trung bình** | **Upload ảnh bằng base64 vào Firestore** | `HomeImages`, `Hairstyles`, `Products` đang lưu data URL trực tiếp vào document Firestore (giới hạn 1 MiB). Nên chuyển sang Firebase Storage hoặc nén ảnh. |
| **Thấp** | **Dữ liệu thật & cấu hình tiệm** | `assets/data/shop_info.json` (`address`, `hotline` đang để `"Đang cập nhật"`), `lib/core/constants/app_constants.dart` (tài khoản VietQR mẫu), thiếu ảnh thật trong `products.json`, `barbers.json`, `style-layer`. Chưa có màn hình Admin sửa `shop/info`. |
| **Thấp** | **Tự động hóa backend** | Chưa có Cloud Functions/cron dọn slot `held` hết hạn và chưa có webhook đối soát thanh toán ngân hàng thật. |
| **Thấp** | **Nền tảng Mobile** | `lib/firebase_options.dart` hiện mới cấu hình Web; cần chạy `flutterfire configure` nếu build Android/iOS. |
