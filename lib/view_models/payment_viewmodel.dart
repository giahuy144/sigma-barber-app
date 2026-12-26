import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/format_utils.dart';
import '../data/models/appointment_model.dart';
import '../data/repositories/booking_repository.dart';

/// ViewModel cho màn Thanh toán QR: theo dõi đơn giữ chỗ, đếm ngược thời gian
/// giữ chỗ, xác nhận đã chuyển khoản và hủy giữ chỗ.
class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._booking, this.appointmentId);

  final BookingRepository _booking;
  final String appointmentId;

  StreamSubscription<AppointmentModel>? _subscription;
  Timer? _timer;
  AppointmentModel? appointment;
  bool isLoading = true;
  bool isBusy = false;
  bool isExpired = false;
  String? error;
  Duration remaining = Duration.zero;

  /// Thời điểm hết hạn giữ chỗ; nếu đơn không có `expiresAt` thì suy ra từ
  /// thời điểm bắt đầu theo dõi + [AppConstants.holdMinutes].
  DateTime? _fallbackDeadline;

  void load() {
    isLoading = true;
    error = null;
    notifyListeners();
    _subscription?.cancel();
    _subscription = _booking.watchAppointment(appointmentId).listen(
      (item) {
        appointment = item;
        isLoading = false;
        _updateCountdown();
        notifyListeners();
      },
      onError: (Object exception) {
        error = exception.toString().replaceFirst('Exception: ', '');
        isLoading = false;
        notifyListeners();
      },
    );
  }

  /// Nội dung chuyển khoản: `<bookingCode> FULL` hoặc `<bookingCode> COC30`.
  String get transferContent {
    final item = appointment;
    if (item == null) return '';
    final suffix = item.paymentOption == 'deposit_30' ? 'COC30' : 'FULL';
    return '${item.bookingCode} $suffix';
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
      bankId: AppConstants.bankId,
      accountNo: AppConstants.accountNo,
      amount: amountToPay,
      addInfo: transferContent,
      accountName: AppConstants.accountName,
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
            .add(const Duration(minutes: AppConstants.holdMinutes)));

    if (item.status != 'awaiting_payment') {
      _timer?.cancel();
      _timer = null;
      isExpired = false;
      remaining = Duration.zero;
      return;
    }

    final diff = deadline.difference(DateTime.now());
    remaining = diff.isNegative ? Duration.zero : diff;
    isExpired = remaining == Duration.zero;
    if (isExpired) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        _updateCountdown();
        notifyListeners();
      });
    }
  }

  /// Gọi khi khách bấm "Tôi đã chuyển khoản".
  Future<bool> confirmTransfer() async {
    if (isBusy) return false;
    if (isExpired) {
      error = 'Đã hết thời gian giữ chỗ. Vui lòng đặt lịch lại.';
      notifyListeners();
      return false;
    }
    isBusy = true;
    error = null;
    notifyListeners();
    try {
      await _booking.confirmTransfer(appointmentId);
      return true;
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Gọi khi khách bấm "Hủy giữ chỗ".
  Future<bool> cancelHold() async {
    if (isBusy) return false;
    isBusy = true;
    error = null;
    notifyListeners();
    try {
      await _booking.cancelHold(appointmentId);
      _timer?.cancel();
      _timer = null;
      return true;
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
