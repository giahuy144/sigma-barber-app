import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/format_utils.dart';
import '../data/models/appointment_model.dart';
import '../data/repositories/booking_repository.dart';

/// ViewModel cho màn Thanh toán QR: theo dõi đơn giữ chỗ, đếm ngược thời gian
/// giữ chỗ, xác nhận đã chuyển khoản và hủy giữ chỗ.
class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(
    this._booking,
    this.appointmentId, {
    String shopHotline = '',
  }) : _shopHotline = shopHotline.trim();

  final BookingRepository _booking;
  final String appointmentId;
  String _shopHotline;

  StreamSubscription<AppointmentModel>? _subscription;
  Timer? _timer;
  AppointmentModel? appointment;
  bool isLoading = true;
  bool isBusy = false;
  bool isExpired = false;
  String? error;
  Duration remaining = Duration.zero;
  bool _disposed = false;

  /// Alias rõ nghĩa cho thời gian giữ chỗ còn lại.
  Duration get remainingTime => remaining;

  /// Cập nhật hotline tiệm dùng trong cảnh báo khi chuyển khoản trễ.
  void setShopHotline(String hotline) {
    final trimmed = hotline.trim();
    if (trimmed.isNotEmpty) _shopHotline = trimmed;
  }

  /// Thời điểm hết hạn giữ chỗ; nếu đơn không có `expiresAt` thì suy ra từ
  /// thời điểm bắt đầu theo dõi + [AppConstants.holdDurationMinutes].
  DateTime? _fallbackDeadline;

  void load() {
    if (_disposed) return;
    isLoading = true;
    error = null;
    _safeNotify();
    _subscription?.cancel();
    _subscription = _booking.watchAppointment(appointmentId).listen(
      (item) {
        if (_disposed) return;
        appointment = item;
        isLoading = false;
        _updateCountdown();
        _safeNotify();
      },
      onError: (Object exception) {
        if (_disposed) return;
        error = exception.toString().replaceFirst('Exception: ', '');
        isLoading = false;
        _safeNotify();
      },
    );
  }

  /// Nội dung chuyển khoản: `<bookingCode> FULL` hoặc `<bookingCode> COC30`.
  String get transferContent {
    final item = appointment;
    if (item == null) return '';
    final existing = item.transferNote.trim();
    if (existing.isNotEmpty) return existing;
    return buildTransferNote(item.bookingCode, item.paymentOption);
  }

  /// Số tiền khách cần chuyển. Ưu tiên `paidAmount`; nếu đơn chưa gán (0) thì
  /// tạm tính theo phương án thanh toán để màn hình vẫn hiển thị đúng.
  int get amountToPay {
    final item = appointment;
    if (item == null) return 0;
    if (item.paidAmount > 0) return item.paidAmount;
    if (item.paymentOption == 'deposit_30') {
      return calculateDeposit(item.totalPrice);
    }
    return item.totalPrice;
  }

  String get vietQrUrl {
    final item = appointment;
    if (item == null) return '';
    return buildVietQrUrl(
      amount: amountToPay,
      transferNote: transferContent,
    );
  }

  /// Đơn đã gửi xác nhận chuyển khoản (không còn ở trạng thái giữ chỗ).
  bool get isAwaitingAdmin =>
      appointment?.status == 'pending' ||
      appointment?.status == 'confirmed' ||
      appointment?.status == 'completed';

  void _updateCountdown() {
    final item = appointment;
    if (item == null) return;
    final deadline = item.expiresAt ??
        (_fallbackDeadline ??= DateTime.now()
            .add(const Duration(minutes: AppConstants.holdDurationMinutes)));

    if (item.status != 'awaiting_payment') {
      _stopTimer();
      isExpired = false;
      remaining = Duration.zero;
      return;
    }

    final diff = deadline.difference(DateTime.now());
    remaining = diff.isNegative ? Duration.zero : diff;
    isExpired = remaining <= Duration.zero;
    if (isExpired) {
      _stopTimer();
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (_disposed) {
          _stopTimer();
          return;
        }
        _updateCountdown();
        _safeNotify();
      });
    }
  }

  /// Gọi khi khách bấm "Tôi đã chuyển khoản".
  Future<bool> confirmTransfer() async {
    if (isBusy || _disposed) return false;
    if (isExpired) {
      error = _buildLateTransferWarning(
        'Đã hết thời gian giữ chỗ nên không thể xác nhận tự động.',
      );
      _safeNotify();
      return false;
    }
    isBusy = true;
    error = null;
    _safeNotify();
    try {
      await _booking.confirmTransfer(appointmentId);
      return true;
    } catch (exception) {
      final raw = exception.toString().replaceFirst('Exception: ', '');
      final lower = raw.toLowerCase();
      final isLateOrTaken = exception is SlotTakenException ||
          lower.contains('hết hạn') ||
          lower.contains('giữ') ||
          lower.contains('chiếm') ||
          lower.contains('trùng') ||
          lower.contains('expired') ||
          lower.contains('taken');
      error = isLateOrTaken ? _buildLateTransferWarning(raw) : raw;
      return false;
    } finally {
      if (!_disposed) {
        isBusy = false;
        _safeNotify();
      }
    }
  }

  /// Gọi khi khách bấm "Hủy giữ chỗ".
  Future<bool> cancelHold() async {
    if (isBusy || _disposed) return false;
    isBusy = true;
    error = null;
    _safeNotify();
    try {
      await _booking.cancelHold(appointmentId);
      _stopTimer();
      return true;
    } catch (exception) {
      if (!_disposed) {
        error = exception.toString().replaceFirst('Exception: ', '');
      }
      return false;
    } finally {
      if (!_disposed) {
        isBusy = false;
        _safeNotify();
      }
    }
  }

  String _buildLateTransferWarning(String detail) {
    final code = appointment?.bookingCode ?? appointmentId;
    final hotlineText = _shopHotline.isNotEmpty
        ? 'hotline $_shopHotline'
        : 'hotline của tiệm';
    return '$detail Nếu bạn đã chuyển khoản trễ, vui lòng liên hệ $hotlineText '
        'và cung cấp mã đặt lịch $code để được hỗ trợ hoàn tiền hoặc đổi giờ.';
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTimer();
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
