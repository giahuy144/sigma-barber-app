# Sigma Barber — đặt lịch cắt tóc nam

Ứng dụng Flutter Web đặt lịch tại tiệm tóc nam theo kiến trúc MVVM + Provider, kết nối **Firebase Authentication** và **Cloud Firestore** (project `sigma-barbie`). Giao diện hỗ trợ desktop, tablet và điện thoại.

## Mục lục

- [Yêu cầu](#yêu-cầu)
- [Cài đặt và chạy](#cài-đặt-và-chạy)
- [Chạy với Firebase Emulator](#chạy-với-firebase-emulator)
- [Thiết lập Firestore & Admin](#thiết-lập-firestore--admin)
- [Các màn hình](#các-màn-hình)
- [Cấu trúc dự án](#cấu-trúc-dự-án)
- [Dữ liệu và bản địa hóa](#dữ-liệu-và-bản-địa-hóa)
- [Kiểm tra và build](#kiểm-tra-và-build)
- [Lưu ý hiện trạng](#lưu-ý-hiện-trạng)

## Yêu cầu

- **Flutter SDK 3.50.3+** (Dart 3.14.3+ — dự án sử dụng `material_ui` và `cupertino_ui`). Nếu máy đang dùng bản cũ hơn, chạy `flutter upgrade` trước khi `flutter pub get`.
- Chrome để chạy Flutter Web.
- Node.js & Firebase CLI (chỉ cần khi deploy `firestore.rules`, chạy Emulator hoặc seed dữ liệu).

Kiểm tra môi trường:

```powershell
flutter --version
flutter doctor
```

## Cài đặt và chạy

Mở PowerShell tại thư mục dự án:

```powershell
cd "D:\Flultter\sigma-barber-app"
flutter pub get
flutter run -d chrome
```

Mặc định ứng dụng kết nối trực tiếp với Firebase thật (`sigma-barbie`) đã cấu hình sẵn trong `lib/firebase_options.dart`, nên thành viên khác chỉ cần pull code về và chạy 2 lệnh trên là dùng được.

### Chạy trên thiết bị khác trong cùng mạng

```powershell
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080
```

### Build và chạy bản web release

```powershell
flutter build web
```

Thư mục kết quả là `build/web`. Phục vụ qua HTTP(S) static server (không mở trực tiếp `index.html` bằng `file://`).

## Chạy với Firebase Emulator

Dành cho việc kiểm thử cục bộ mà không ảnh hưởng dữ liệu Firestore chung của nhóm:

```powershell
# Terminal 1: Khởi động Emulator (Auth: 9099, Firestore: 8081, UI: 4000)
firebase emulators:start

# Terminal 2: Nạp dữ liệu mẫu vào Emulator
node tool/seed_firestore_emulator.js

# Chạy Flutter Web trỏ vào Emulator
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

## Thiết lập Firestore & Admin

Các bước này chỉ cần chủ dự án thực hiện **1 lần** trên project `sigma-barbie`:

1. **Deploy Security Rules** (bắt buộc để mở quyền `appointments`, `slots` và giới hạn ghi danh mục chỉ cho Admin):
   ```powershell
   firebase deploy --only firestore:rules --project sigma-barbie
   ```
2. **Cấp quyền Admin:** Vào Firebase Console → Firestore Database → tạo collection `admins` với **Document ID = UID** của tài khoản admin (lấy ở Authentication → Users), có thể thêm field `role: "admin"`.
3. **Seed dữ liệu mẫu lên Production** (nếu database trống/thiếu dữ liệu):
   ```powershell
   node seed/seed.js
   ```
   Script đọc trực tiếp từ `assets/data/*.json` và ghi vào `services`, `products`, `hairstyles`, `barbers`, `timeSlots`, `shop/info`, `shop/homeImages` với `merge: true`. Yêu cầu file `seed/serviceAccountKey.json` đặt cục bộ (đã được chặn trong `.gitignore`, **không** commit/push lên GitHub).

> Tài khoản giả lập (`khach@test.com` / `admin@test.com`, mật khẩu `123456`) chỉ còn dùng trong `MockAuthRepository` phục vụ automated test (`test/app_smoke_test.dart`), không dùng cho đăng nhập Firebase thật.

## Các màn hình

- **Khách hàng / Công khai:**
  - `/` Trang chủ, `/services` Dịch vụ, `/pricing` Bảng giá, `/products` Sản phẩm.
  - `/booking` Đặt lịch (chọn nhiều dịch vụ, thợ, ngày tối đa 14 ngày, khung giờ liên tiếp real-time từ Firestore `slots`).
  - `/payment-qr` Thanh toán VietQR & đếm ngược giữ chỗ 10 phút.
  - `/appointments` Lịch hẹn của tôi (lọc tab, hủy có tính hoàn/giữ theo chính sách 2 giờ, xem mã QR đặt lịch).
  - `/login`, `/register`, `/profile` (ẩn/hiện mật khẩu, báo lỗi inline, quên mật khẩu, quay lại đúng trang sau khi đăng nhập, chuẩn hóa SĐT).
- **Quản trị (yêu cầu `admins/<uid>`):**
  - `/admin` Dashboard lịch hẹn & doanh thu (lọc 4 trạng thái, thêm/sửa/xóa, xác nhận/từ chối/hoàn thành/vắng mặt/đã hoàn tiền, quét QR check-in).
  - `/admin/pricing` Dịch vụ & bảng giá.
  - `/admin/products` Sản phẩm.
  - `/admin/barbers` Thợ cắt tóc.
  - `/admin/hairstyles` Kiểu tóc.
  - `/admin/home-images` Ảnh trang chủ.
  - `/admin/scan` Quét mã QR check-in.

## Cấu trúc dự án

```text
lib/
  core/
    constants/       Màu sắc và hằng số nghiệp vụ (AppColors, AppConstants)
    localization/    Lớp truy cập chuỗi giao diện (AppStrings)
    theme/           Theme và design tokens
    utils/           Tiện ích định dạng, giá, khung giờ, lưu trữ & chọn ảnh web
  data/
    models/          Model dịch vụ, sản phẩm, thợ, kiểu tóc, lịch hẹn, slot, user...
    repositories/    Hợp đồng dữ liệu
      firebase/      Auth, Salon, Booking, Appointment repository trên Firebase
      mock/          Repository giả lập dùng cho test
  view_models/       Trạng thái và nghiệp vụ theo MVVM
  views/
    public/          Trang chủ, dịch vụ, bảng giá, sản phẩm
    booking/         Đặt lịch, lịch hẹn của tôi, thanh toán QR
    auth/            Splash, đăng nhập, đăng ký, hồ sơ
    admin/           Dashboard lịch hẹn, quản lý giá/SP/thợ/kiểu tóc/ảnh, quét QR
    shared/          Layout và widget dùng chung
assets/
  data/              Dữ liệu mẫu JSON (nguồn chuẩn cho seed)
  l10n/              Chuỗi tiếng Việt (app_vi.arb)
  images/            Ảnh cục bộ
  fonts/             Be Vietnam Pro & DM Serif Display
seed/
  seed.js            Script seed Production (Firebase Admin SDK)
tool/
  seed_firestore_emulator.js / .ps1   Script seed Emulator (Bearer owner)
```

## Dữ liệu và bản địa hóa

- `assets/data/services.json`, `products.json`, `barbers.json`, `hairstyles.json`, `time_slots.json`, `shop_info.json`.
- `assets/l10n/app_vi.arb`: chuỗi giao diện tiếng Việt.
- Nguồn dữ liệu thực tế được đăng ký trong `MultiProvider` tại `lib/main.dart`: cả 4 repository (`AuthRepository`, `SalonRepository`, `BookingRepository`, `AppointmentRepository`) đều đang dùng bản `Firebase*Repository`.

## Kiểm tra và build

```powershell
flutter analyze
flutter test
flutter build web
```

Kết quả kiểm tra gần nhất (2026-12-29):
- `flutter analyze`: **No issues found!**
- `flutter test`: **42/42 pass**
- `flutter build web`: **PASS** (Wasm dry run succeeded)

## Lưu ý hiện trạng

- `lib/firebase_options.dart` hiện mới cấu hình nền tảng **Web** (`kIsWeb`). Nếu chạy Android/iOS cần cấu hình thêm qua `flutterfire configure`.
- `seed/serviceAccountKey.json`, `seed/node_modules/` và `firestore-debug.log` đã được loại trừ trong `.gitignore`.
- Thiết kế tham chiếu: [Figma — sigma-barber](https://www.figma.com/design/1TAaLdn5jNLYNKrLnFTNm5/sigma-barber?node-id=0-1).
- Chi tiết các mục đã hoàn thành và còn thiếu xem tại [REVIEW.md](REVIEW.md).
