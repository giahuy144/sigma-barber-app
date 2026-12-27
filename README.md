# barber_shop_booking

A new Flutter project.

## Chạy bản demo

```powershell
flutter run -d chrome
```

Tài khoản khách demo (dữ liệu mock trong bộ nhớ):

- Email: `demo@sigmabarber.vn`
- Mật khẩu: `demo123`

Tài khoản này chỉ dùng để trình diễn. Tài khoản và lịch hẹn không được lưu bền
vững sau khi khởi động lại ứng dụng.

Tài khoản admin demo:

- Email: `admin@test.com`
- Mật khẩu: `123456`

Danh mục demo có dịch vụ cắt tóc, uốn tóc và phục hồi tóc chuyên sâu. Khách có
thể chat trực tiếp với tiệm để được tư vấn về nhuộm/tẩy. Để đặt, khách chọn
“Nhuộm/tẩy tóc theo tư vấn”, nhập tình trạng tóc và giờ mong muốn. Tiệm gửi báo
giá/thời lượng qua chat; khách xem trong mục Lịch hẹn và đồng ý thì hệ thống
mới kiểm tra rồi giữ khung giờ. Yêu cầu chưa giữ giờ và không thu cọc.

Tài khoản admin xem yêu cầu ở tab “Yêu cầu nhuộm/tẩy”, nhập số lần tẩy, giá và
thời lượng để gửi báo giá. Khách chấp nhận báo giá trong mục Lịch hẹn thì lịch
mới được xác nhận và chiếm khung giờ.

## Quy tắc đặt lịch demo

- Đặt trước tối đa 14 ngày, trước giờ hẹn ít nhất 60 phút; mỗi khách có tối đa
  2 lịch đang giữ chỗ, chờ xác nhận hoặc đã xác nhận.
- Khung giờ bắt đầu linh hoạt theo từng 15 phút. Thời lượng dịch vụ vẫn được
  dùng nội bộ để khóa đủ các khung liên tiếp, tránh đặt trùng thợ.
- Khung giờ được giữ 10 phút trong lúc khách xác nhận. Hết hạn thì khung giờ
  được trả lại; khách cần tạo lượt đặt mới.
- Không thu cọc, không thanh toán online; khách thanh toán tại tiệm sau khi
  hoàn thành dịch vụ. Khách có thể hủy trước giờ hẹn mà không mất phí; không
  thể tự hủy sau khi giờ hẹn bắt đầu.
- Dịch vụ phục hồi tóc demo là 250.000đ/60 phút.

Đây là quy tắc mô phỏng cho bản demo, không thay thế chính sách kinh doanh thực
tế. Đặt lịch không yêu cầu thanh toán online; lịch hẹn và chat hiện dùng dữ liệu
giả lập trong bộ nhớ demo.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
