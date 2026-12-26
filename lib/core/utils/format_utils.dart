import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

// ---------------------------------------------------------------------------
// Tiền tệ & thời gian
// ---------------------------------------------------------------------------

/// Định dạng tiền VNĐ: `180.000 ₫`.
String formatVnd(num amount) =>
    '${NumberFormat.decimalPattern('vi').format(amount.round())} ₫';

/// Ngày dạng `dd/MM/yyyy`.
String formatDate(DateTime date) => DateFormat('dd/MM/yyyy').format(date);

/// Ngày dạng `yyyy-MM-dd` (dùng cho Firestore / slotId).
String formatDateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// Giờ dạng `HH:mm`.
String formatTime(DateTime time) => DateFormat('HH:mm').format(time);

/// Giờ + ngày dạng `HH:mm dd/MM/yyyy`.
String formatDateTime(DateTime time) =>
    DateFormat('HH:mm dd/MM/yyyy').format(time);

/// Đồng hồ đếm ngược `mm:ss` (không bao giờ âm).
String formatCountdown(Duration remaining) {
  final safe = remaining.isNegative ? Duration.zero : remaining;
  final minutes = safe.inMinutes.toString().padLeft(2, '0');
  final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

// ---------------------------------------------------------------------------
// Mã đặt lịch & URL VietQR
// ---------------------------------------------------------------------------

/// Sinh mã đặt lịch dạng `DLxxxxxx` (DL + 6 chữ số).
String generateBookingCode([DateTime? at]) {
  final time = at ?? DateTime.now();
  return 'DL${DateFormat('HHmmss').format(time)}';
}

/// Dựng URL ảnh VietQR động từ thông tin tài khoản.
///
/// Ví dụ:
/// `https://img.vietqr.io/image/970422-0123456789-compact2.png?amount=180000&addInfo=DL123456%20FULL&accountName=SIGMA%20BARBER`
String buildVietQrUrl({
  required String bankId,
  required String accountNo,
  required int amount,
  required String addInfo,
  String accountName = kBankAccountName,
  String template = AppConstants.vietQrTemplate,
  String baseUrl = 'https://img.vietqr.io/image',
}) {
  final encodedInfo = Uri.encodeQueryComponent(addInfo);
  final encodedName = Uri.encodeQueryComponent(accountName);
  return '$baseUrl/$bankId-$accountNo-$template.png'
      '?amount=$amount&addInfo=$encodedInfo&accountName=$encodedName';
}

// ---------------------------------------------------------------------------
// Nghiệp vụ cọc / hủy lịch
// ---------------------------------------------------------------------------

/// Tiền cọc 30% làm tròn tới 1.000đ.
int calculateDeposit(int totalPrice) {
  final raw = totalPrice * AppConstants.depositRate;
  return (raw / 1000).round() * 1000;
}

/// Ghép `date` (yyyy-MM-dd) và `timeSlot` (HH:mm) thành DateTime.
DateTime? parseAppointmentDateTime(String date, String timeSlot) {
  final day = DateTime.tryParse(date.trim());
  final parts = timeSlot.trim().split(':');
  if (day == null || parts.length < 2) return day;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return day;
  return DateTime(day.year, day.month, day.day, hour, minute);
}

/// Số tiền tiệm giữ lại khi khách hủy lịch.
///
/// - Hủy trước >= 2 giờ: giữ 0 (hoàn 100% số đã chuyển).
/// - Hủy dưới 2 giờ: giữ 30% giá trị đơn nhưng không vượt quá số tiền khách
///   đã chuyển.
int calculateRetainedAmount({
  required int paidAmount,
  required int totalPrice,
  required Duration untilAppointment,
}) {
  if (untilAppointment >=
      const Duration(hours: AppConstants.freeCancelHours)) {
    return 0;
  }
  final due = (totalPrice * AppConstants.lateCancelRetentionRate).round();
  return due < paidAmount ? due : paidAmount;
}

/// Số tiền được hoàn lại khi khách hủy lịch.
int calculateRefundAmount({
  required int paidAmount,
  required int totalPrice,
  required Duration untilAppointment,
}) {
  final retained = calculateRetainedAmount(
    paidAmount: paidAmount,
    totalPrice: totalPrice,
    untilAppointment: untilAppointment,
  );
  final refund = paidAmount - retained;
  return refund > 0 ? refund : 0;
}
