// Chủ sở hữu: TV4.
// Chính sách hoàn tiền / giữ chỗ / doanh thu cho lịch hẹn (mục 4.6 tài liệu V6).
// Toàn bộ phép tính dùng số nguyên VNĐ, không dùng double.
import 'dart:math' as math;

/// Lỗi nghiệp vụ có thông báo thân thiện để hiển thị cho người dùng.
class AppointmentException implements Exception {
  const AppointmentException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kết quả tính tiền khi hủy / từ chối / khách vắng.
class RefundOutcome {
  const RefundOutcome({
    required this.refundAmount,
    required this.refundStatus,
    required this.revenueAmount,
  });

  /// Số tiền cần hoàn cho khách (VNĐ).
  final int refundAmount;

  /// 'none' | 'refund_pending' | 'refunded'.
  final String refundStatus;

  /// Doanh thu tiệm được ghi nhận (VNĐ).
  final int revenueAmount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RefundOutcome &&
          refundAmount == other.refundAmount &&
          refundStatus == other.refundStatus &&
          revenueAmount == other.revenueAmount;

  @override
  int get hashCode => Object.hash(refundAmount, refundStatus, revenueAmount);

  @override
  String toString() =>
      'RefundOutcome(refundAmount: $refundAmount, refundStatus: $refundStatus, '
      'revenueAmount: $revenueAmount)';
}

class AppointmentPolicy {
  AppointmentPolicy._();

  // Đồng bộ với AppConstants của TV2.
  static const int cancelFreeHours = 2;
  static const int retentionPercent = 30;
  static const int roundingUnit = 1000;
  static const int noShowGraceMinutes = 15;

  static const String statusAwaitingPayment = 'awaiting_payment';
  static const String statusPending = 'pending';
  static const String statusConfirmed = 'confirmed';
  static const String statusCompleted = 'completed';
  static const String statusCancelled = 'cancelled';
  static const String statusNoShow = 'no_show';

  static const String refundNone = 'none';
  static const String refundPending = 'refund_pending';
  static const String refunded = 'refunded';

  /// Các trạng thái khách được phép tự hủy.
  static const Set<String> cancellableStatuses = {
    statusAwaitingPayment,
    statusPending,
    statusConfirmed,
  };

  /// Tiền tố đánh dấu lý do từ chối thuộc lỗi phía tiệm (hoàn 100%).
  /// Hợp đồng `reject(id, reason)` chỉ có chuỗi lý do nên TV4 mã hoá loại lý do
  /// vào chuỗi này; khi lưu Firestore sẽ bỏ tiền tố để hiển thị sạch.
  static const String shopFaultPrefix = '[shop_fault] ';
  static const String defaultRejectNoPayment = 'Không nhận được tiền';
  static const String defaultRejectShopFault = 'Lỗi từ phía tiệm';

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _timePattern = RegExp(r'^\d{2}:\d{2}$');

  /// Khoản tiệm giữ lại khi hủy muộn / khách vắng = 30% totalPrice làm tròn 1.000đ.
  static int retentionAmount(int totalPrice) {
    if (totalPrice <= 0) return 0;
    final raw = totalPrice * retentionPercent ~/ 100;
    return (raw + roundingUnit ~/ 2) ~/ roundingUnit * roundingUnit;
  }

  /// Khách tự hủy lịch.
  ///
  /// - Trạng thái không hợp lệ -> ném [AppointmentException].
  /// - `awaiting_payment` hoặc `paidAmount <= 0`: không phát sinh hoàn tiền.
  /// - Trước giờ hẹn từ [cancelFreeHours] giờ trở lên: hoàn 100% đã trả.
  /// - Dưới [cancelFreeHours] giờ: tiệm giữ lại 30% totalPrice (không vượt quá
  ///   số đã trả), hoàn phần vượt; doanh thu = khoản giữ lại.
  static RefundOutcome customerCancel({
    required String status,
    required int totalPrice,
    required int paidAmount,
    required DateTime appointmentStart,
    required DateTime now,
  }) {
    if (!cancellableStatuses.contains(status)) {
      throw AppointmentException(
        'Không thể hủy lịch hẹn ở trạng thái "$status".',
      );
    }
    if (status == statusAwaitingPayment || paidAmount <= 0) {
      return const RefundOutcome(
        refundAmount: 0,
        refundStatus: refundNone,
        revenueAmount: 0,
      );
    }
    final paid = paidAmount;
    final timeUntilAppointment = appointmentStart.difference(now);
    if (timeUntilAppointment >= const Duration(hours: cancelFreeHours)) {
      return RefundOutcome(
        refundAmount: paid,
        refundStatus: refundPending,
        revenueAmount: 0,
      );
    }
    final retained = retentionAmount(totalPrice);
    final kept = math.min(paid, retained);
    final refund = paid > retained ? paid - retained : 0;
    return RefundOutcome(
      refundAmount: refund,
      refundStatus: refund > 0 ? refundPending : refundNone,
      revenueAmount: kept,
    );
  }

  /// Admin từ chối đơn đang chờ xác nhận.
  ///
  /// - Bắt buộc có lý do.
  /// - Mặc định (không nhận được tiền): không hoàn tiền, doanh thu 0.
  /// - Lỗi từ phía tiệm (reason có tiền tố [shopFaultPrefix]): hoàn 100% đã trả.
  static RefundOutcome adminReject({
    required int paidAmount,
    required String reason,
  }) {
    if (reason.trim().isEmpty || cleanRejectReason(reason).isEmpty) {
      throw const AppointmentException('Vui lòng nhập lý do từ chối.');
    }
    if (!isShopFaultReason(reason) || paidAmount <= 0) {
      return const RefundOutcome(
        refundAmount: 0,
        refundStatus: refundNone,
        revenueAmount: 0,
      );
    }
    return RefundOutcome(
      refundAmount: paidAmount,
      refundStatus: refundPending,
      revenueAmount: 0,
    );
  }

  /// Khách vắng mặt: tiệm giữ lại 30% totalPrice.
  ///
  /// - Cọc 30%: khoản giữ lại = tiền cọc -> không hoàn.
  /// - Trả 100%: hoàn phần tiền vượt khoản giữ lại.
  /// - Doanh thu = khoản giữ lại (không vượt quá số đã trả).
  static RefundOutcome noShow({
    required int totalPrice,
    required int paidAmount,
  }) {
    if (paidAmount <= 0) {
      return const RefundOutcome(
        refundAmount: 0,
        refundStatus: refundNone,
        revenueAmount: 0,
      );
    }
    final retained = retentionAmount(totalPrice);
    final kept = math.min(paidAmount, retained);
    final refund = paidAmount > retained ? paidAmount - retained : 0;
    return RefundOutcome(
      refundAmount: refund,
      refundStatus: refund > 0 ? refundPending : refundNone,
      revenueAmount: kept,
    );
  }

  /// Đơn hoàn thành: doanh thu = totalPrice.
  static int completionRevenue(int totalPrice) =>
      totalPrice < 0 ? 0 : totalPrice;

  // ---------------------------------------------------------------------------
  // Kiểm tra chuyển trạng thái
  // ---------------------------------------------------------------------------

  /// `pending -> confirmed`.
  static void ensureCanConfirm(String status) {
    if (status != statusPending) {
      throw const AppointmentException(
        'Chỉ có thể xác nhận lịch đang chờ xác nhận.',
      );
    }
  }

  /// `pending -> cancelled` (Admin từ chối).
  static void ensureCanReject(String status) {
    if (status != statusPending) {
      throw const AppointmentException(
        'Chỉ có thể từ chối lịch đang chờ xác nhận.',
      );
    }
  }

  /// `confirmed -> completed`.
  static void ensureCanComplete(String status) {
    if (status != statusConfirmed) {
      throw const AppointmentException(
        'Chỉ có thể hoàn thành lịch đã xác nhận.',
      );
    }
  }

  /// `confirmed -> no_show`, chỉ sau giờ hẹn [noShowGraceMinutes] phút.
  static void ensureCanMarkNoShow({
    required String status,
    required DateTime appointmentStart,
    required DateTime now,
  }) {
    if (status != statusConfirmed) {
      throw const AppointmentException(
        'Chỉ có thể đánh dấu khách vắng cho lịch đã xác nhận.',
      );
    }
    final earliest = appointmentStart.add(
      const Duration(minutes: noShowGraceMinutes),
    );
    if (now.isBefore(earliest)) {
      throw const AppointmentException(
        'Chỉ có thể đánh dấu khách vắng sau giờ hẹn 15 phút.',
      );
    }
  }

  /// `cancelled` + đang chờ hoàn tiền + số tiền hoàn > 0 -> `refunded`.
  static void ensureCanMarkRefunded({
    required String status,
    required String refundStatus,
    required int refundAmount,
  }) {
    if (status != statusCancelled) {
      throw const AppointmentException(
        'Chỉ có thể xác nhận hoàn tiền cho lịch đã hủy.',
      );
    }
    if (refundStatus != refundPending) {
      throw const AppointmentException(
        'Lịch hẹn không có yêu cầu hoàn tiền đang chờ.',
      );
    }
    if (refundAmount <= 0) {
      throw const AppointmentException('Số tiền hoàn không hợp lệ.');
    }
  }

  // ---------------------------------------------------------------------------
  // Mã hoá lý do từ chối
  // ---------------------------------------------------------------------------

  /// Mã hoá lý do từ chối từ giao diện thành chuỗi gửi repository.
  static String encodeRejectReason({
    required bool shopFault,
    required String detail,
  }) {
    final trimmed = detail.trim();
    if (trimmed.isEmpty) {
      throw const AppointmentException('Vui lòng nhập lý do từ chối.');
    }
    if (!shopFault) return trimmed;
    if (trimmed.startsWith(shopFaultPrefix)) return trimmed;
    return '$shopFaultPrefix$trimmed';
  }

  static bool isShopFaultReason(String reason) =>
      reason.trimLeft().startsWith(shopFaultPrefix);

  /// Lý do sạch để lưu Firestore / hiển thị.
  static String cleanRejectReason(String reason) {
    final trimmed = reason.trim();
    if (trimmed == shopFaultPrefix.trim()) return '';
    if (trimmed.startsWith(shopFaultPrefix)) {
      return trimmed.substring(shopFaultPrefix.length).trim();
    }
    return trimmed;
  }

  // ---------------------------------------------------------------------------
  // Ngày giờ hẹn
  // ---------------------------------------------------------------------------

  /// Chuẩn hoá khoảng ngày thống kê doanh thu (yyyy-MM-dd, tính cả hai đầu).
  static bool isValidDateString(String value) {
    if (!_datePattern.hasMatch(value)) return false;
    final parts = value.split('-').map(int.tryParse).toList();
    if (parts.any((e) => e == null)) return false;
    final year = parts[0]!, month = parts[1]!, day = parts[2]!;
    final parsed = DateTime(year, month, day);
    return parsed.year == year && parsed.month == month && parsed.day == day;
  }

  /// Ghép ngày `yyyy-MM-dd` và giờ `HH:mm` thành DateTime local.
  static DateTime appointmentStart(String date, String timeSlot) {
    if (!isValidDateString(date) || !_timePattern.hasMatch(timeSlot)) {
      throw const AppointmentException(
        'Ngày hoặc giờ hẹn không đúng định dạng (yyyy-MM-dd / HH:mm).',
      );
    }
    final dateParts = date.split('-').map(int.parse).toList();
    final timeParts = timeSlot.split(':').map(int.parse).toList();
    final hour = timeParts[0];
    final minute = timeParts[1];
    if (hour > 23 || minute > 59) {
      throw const AppointmentException('Giờ hẹn không hợp lệ.');
    }
    return DateTime(
      dateParts[0],
      dateParts[1],
      dateParts[2],
      hour,
      minute,
    );
  }

  /// Định dạng ngày `yyyy-MM-dd` từ DateTime local.
  static String formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
