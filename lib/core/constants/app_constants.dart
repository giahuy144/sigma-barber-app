// Hằng số nghiệp vụ dùng chung (TV2) — giữ chỗ, cọc, chính sách hủy, VietQR.

/// Tên chủ tài khoản / tên tiệm mẫu (không dấu cho tên tài khoản VietQR).
const String kBankAccountName = 'SIGMA BARBER';

class AppConstants {
  AppConstants._();

  // --- Giữ chỗ & thanh toán -------------------------------------------------
  /// Thời gian giữ chỗ (phút).
  static const int holdDurationMinutes = 10;

  /// Alias tương thích ngược cho code hiện có.
  static const int holdMinutes = holdDurationMinutes;

  /// Tỷ lệ đặt cọc (30%).
  static const double depositRate = 0.3;

  /// Mốc hủy miễn phí (giờ): hủy trước >= 2 giờ hoàn 100% số tiền đã chuyển.
  static const int freeCancelBeforeHours = 2;

  /// Alias tương thích ngược cho code hiện có.
  static const int freeCancelHours = freeCancelBeforeHours;

  /// Tỷ lệ tiệm giữ lại khi hủy dưới 2 giờ (30% giá trị đơn).
  static const double lateCancelRetentionRate = 0.3;

  // --- Thông tin ngân hàng nhận tiền mẫu (VietQR) --------------------------
  static const String bankId = '970422'; // MB Bank
  static const String bankName = 'MB Bank';
  static const String accountNo = '0123456789';
  static const String accountName = kBankAccountName;
  static const String vietQrTemplate = 'compact2';

  /// ID dịch vụ nhuộm/tẩy cần tư vấn (khớp `assets/data/services.json`).
  static const String dyeServiceId = 'svc-color';
}
