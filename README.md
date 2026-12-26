# Sigma Barber — đặt lịch cắt tóc nam

Ứng dụng Flutter Web đặt lịch tại tiệm tóc nam. Giao diện hỗ trợ desktop, tablet và điện thoại; dữ liệu dịch vụ, thợ, kiểu tóc và khung giờ hiện được nạp từ JSON trong `assets/data/`. Repository mock giúp có thể thay nguồn dữ liệu bằng Firebase/API mà không phải viết lại giao diện.

## Mục lục

- [Yêu cầu](#yêu-cầu)
- [Cài đặt và chạy](#cài-đặt-và-chạy)
- [Tài khoản dùng thử](#tài-khoản-dùng-thử)
- [Các màn hình](#các-màn-hình)
- [Cấu trúc dự án](#cấu-trúc-dự-án)
- [Dữ liệu và bản địa hóa](#dữ-liệu-và-bản-địa-hóa)
- [Kiểm tra và build](#kiểm-tra-và-build)
- [Ghi chú hiện trạng](#ghi-chú-hiện-trạng)

## Yêu cầu

- Flutter SDK (Dart 3 trở lên).
- Chrome để chạy thử Flutter Web trên máy tính.
- Git nếu bạn cần lấy mã nguồn hoặc chuyển nhánh.

Kiểm tra Flutter đã cài:

```powershell
flutter --version
flutter doctor
```

Nếu `flutter` chưa nằm trong PATH trên Windows, thay `flutter` trong các lệnh bên dưới bằng đường dẫn đầy đủ, ví dụ `D:\flutter\bin\flutter.bat`.

## Cài đặt và chạy

Mở PowerShell tại thư mục dự án:

```powershell
cd "D:\phờ lút tơ\sigma-barber"
flutter pub get
flutter run -d chrome
```

Flutter sẽ biên dịch ứng dụng và mở Chrome. Khi chạy ở chế độ debug, lưu thay đổi trong mã nguồn thường sẽ tự tải lại trang.

### Chạy trên thiết bị khác trong cùng mạng

Khởi động máy chủ web development:

```powershell
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080
```

Mở địa chỉ mà Flutter in ra trên máy tính hoặc thiết bị cùng mạng. Nếu Windows Firewall hỏi quyền truy cập mạng, cho phép trên mạng riêng để thiết bị khác kết nối được.

### Chạy ứng dụng sau khi build

Tạo bản web release:

```powershell
flutter build web
```

Thư mục kết quả là `build/web`. Có thể phục vụ thư mục này bằng web server tĩnh; không mở trực tiếp `index.html` bằng `file://` vì ứng dụng cần được tải qua HTTP(S). Ví dụ dùng Dart:

```powershell
dart pub global activate dhttpd
dhttpd --path build/web --port 8080
```

Sau đó mở `http://localhost:8080`.

## Tài khoản dùng thử

Đăng nhập hiện chạy bằng repository giả lập, không cần Firebase:

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Khách hàng | `khach@test.com` | `123456` |
| Quản trị | `admin@test.com` | `123456` |

Tài khoản admin có thể mở chức năng quản lý bảng giá sau khi đăng nhập. Đây là thông tin thử nghiệm cho môi trường demo, không dùng cho sản phẩm thật.

## Các màn hình

- **Trang chủ:** giới thiệu tiệm và lối tắt đến dịch vụ, bảng giá, đặt lịch.
- **Dịch vụ và bảng giá:** xem dịch vụ, giá và thông tin liên quan.
- **Đặt lịch:** chọn dịch vụ, thợ, ngày/giờ và nhập thông tin liên hệ; tổng tiền tính theo các dịch vụ đã chọn.
- **Lịch hẹn:** xem lịch sắp tới, đã hoàn thành hoặc đã hủy; có thao tác hủy và đổi lịch.
- **Tài khoản:** đăng nhập, đăng ký, xem/cập nhật hồ sơ và đăng xuất.
- **Quản lý bảng giá:** thêm, sửa, xóa và bật/tắt dịch vụ. Thay đổi được phản ánh ngay ở bảng giá và bước chọn dịch vụ trong đặt lịch của phiên đang mở.

Một số màn hình cũ trong dự án như quét mã và QR thanh toán vẫn là phần khung/chưa hoàn thiện thành luồng thanh toán thực tế.

## Cấu trúc dự án

```text
lib/
  core/
    constants/       Màu và hằng số dùng chung
    localization/    Lớp truy cập chuỗi giao diện
    theme/           Theme và design tokens
    utils/           Tiện ích định dạng, giá và khung giờ
  data/
    models/          Model dịch vụ, thợ, lịch hẹn...
    repositories/    Hợp đồng dữ liệu và repository mock
  view_models/       Trạng thái và nghiệp vụ cho màn hình
  views/
    public/          Trang chủ, dịch vụ, bảng giá
    booking/         Đặt lịch và quản lý lịch hẹn
    auth/            Đăng nhập, đăng ký, hồ sơ
    admin/           Quản lý bảng giá
    shared/          Widget dùng chung
assets/
  data/              Dữ liệu demo JSON
  l10n/              Chuỗi giao diện ARB
  figma/             Hình ảnh sử dụng trong giao diện
```

`main.dart` đăng ký repository và ViewModel qua Provider, khai báo theme, bản địa hóa và route ứng dụng.

## Dữ liệu và bản địa hóa

- `assets/data/services.json`: danh sách dịch vụ và thông tin giá.
- `assets/data/barbers.json`: danh sách thợ.
- `assets/data/hairstyles.json`: dữ liệu kiểu tóc.
- `assets/data/time_slots.json`: khung giờ demo.
- `assets/l10n/app_vi.arb`: chuỗi tiếng Việt của giao diện.
- Màu sắc, chữ, khoảng cách và bo góc nằm trong `lib/core/theme/` và `lib/core/constants/`.

Khi thêm asset mới, khai báo thư mục hoặc tệp trong phần `flutter.assets` của `pubspec.yaml`, sau đó chạy lại `flutter pub get` nếu cần.

## Kiểm tra và build

Phân tích tĩnh mã nguồn:

```powershell
flutter analyze
```

Chạy test hiện có:

```powershell
flutter test
```

Build Flutter Web:

```powershell
flutter build web
```

## Ghi chú hiện trạng

- Ứng dụng đang khởi tạo `MockAuthRepository`, `MockSalonRepository`, `MockBookingRepository` và `MockAppointmentRepository`. Firebase package có trong dependencies nhưng các luồng demo hiện chưa kết nối Firebase/API.
- Dữ liệu bảng giá chỉnh trong admin chỉ tồn tại trong bộ nhớ của ứng dụng; tải lại trang sẽ nạp lại dữ liệu JSON ban đầu.
- Đăng ký, đăng nhập, đặt lịch và đổi/hủy lịch là mô phỏng phục vụ demo, chưa có xác thực, lưu trữ hoặc đồng bộ đa thiết bị.
- Thiết kế tham chiếu: [Figma — sigma-barber](https://www.figma.com/design/1TAaLdn5jNLYNKrLnFTNm5/sigma-barber?node-id=0-1).
