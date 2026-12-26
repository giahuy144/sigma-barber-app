import 'package:flutter/material.dart';

/// Bảng màu V6 — nền đen, thẻ xám tối, nhấn vàng đồng.
class AppColors {
  /// Nền chính `#121212`.
  static const background = Color(0xFF121212);

  /// Nền thẻ / surface `#1E1E1E`.
  static const surface = Color(0xFF1E1E1E);

  /// Nền phụ nhạt hơn surface một chút (ô nhập đang chọn, chip disabled...).
  static const surfaceAlt = Color(0xFF2A2A2A);

  /// Màu nhấn vàng đồng `#D4AF37`.
  static const brand = Color(0xFFD4AF37);
  static const brandDark = Color(0xFFB08D26);

  /// Màu chữ đặt trên nền vàng đồng.
  static const onBrand = Color(0xFF121212);

  /// Chữ sáng trên nền tối.
  static const ink = Color(0xFFF5F5F5);

  /// Chữ phụ / mô tả.
  static const muted = Color(0xFFA3A3A3);

  /// Đường viền / divider.
  static const line = Color(0xFF2E2E2E);

  /// Trạng thái thành công / lỗi.
  static const success = Color(0xFF4CAF50);
  static const error = Color(0xFFE57373);

  // ---------------------------------------------------------------------------
  // Tên cũ đang được các màn hình TV2/TV3/TV4 sử dụng — giữ nguyên tên để
  // không phải sửa các file ngoài phạm vi TV1, nhưng trỏ về palette tối V6.
  // ---------------------------------------------------------------------------

  /// Tương đương [background] (nền chính).
  static const canvas = background;

  /// Nền phụ / card tối (tương đương [surface]).
  static const soft = surface;

  /// Nền nhấn nhẹ pha vàng đồng (chip/nhãn đang chọn).
  static const sand = Color(0xFF2B2617);
}
