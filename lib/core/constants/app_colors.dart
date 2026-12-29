import 'package:material_ui/material_ui.dart';

/// Bảng màu lấy từ Figma `sigma-barber` (nền sáng, tông nâu ấm).
///
/// Các tên cũ (`background`, `surface`, `onBrand`...) vẫn được giữ để những
/// màn hình hiện có dùng chung một nguồn màu duy nhất.
class AppColors {
  /// Nền trắng tinh — dùng cho thẻ, header, biểu mẫu.
  static const canvas = Color(0xFFFFFFFF);

  /// Nền trang hơi ấm `#F7F5F2` (Figma "soft").
  static const soft = Color(0xFFF7F5F2);

  /// Nền chính của các màn hình ứng dụng (trùng tông nền trang Figma).
  static const background = soft;

  /// Nền bề mặt thẻ / dialog.
  static const surface = canvas;

  /// Nền phụ cho ô nhập, trạng thái hover, chip chưa chọn.
  static const surfaceAlt = Color(0xFFF4F0EC);

  /// Tông be đậm `#EFE5DB` (nhãn, dải nhấn nhẹ).
  static const sand = Color(0xFFEFE5DB);

  /// Màu thương hiệu nâu `#725744`.
  static const brand = Color(0xFF725744);
  static const brandDark = Color(0xFF594332);
  static const onBrand = Colors.white;

  /// Chữ chính `#1F1F1F`.
  static const ink = Color(0xFF1F1F1F);

  /// Chữ phụ / mô tả `#7A746E`.
  static const muted = Color(0xFF7A746E);

  /// Đường viền / chia cách `#EAE4DE`.
  static const line = Color(0xFFEAE4DE);

  /// Trạng thái thành công / cảnh báo / lỗi.
  static const success = Color(0xFF39735A);
  static const warning = Color(0xFFB7791F);
  static const error = Color(0xFFB44336);

  /// Màu nhấn nhẹ cho trạng thái đang chờ (tông nâu vàng).
  static const pending = Color(0xFF9A6B2F);
}
