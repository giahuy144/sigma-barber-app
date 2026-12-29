import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/format_utils.dart';
import '../data/models/appointment_model.dart';
import '../data/repositories/appointment_repository.dart';

/// Kết quả tính toán hoàn tiền dự kiến khi khách hủy lịch.
typedef RefundEstimate = ({
  bool isFreeCancel,
  int retainedAmount,
  int refundAmount,
  Duration untilAppointment,
});

/// ViewModel cho màn "Lịch hẹn của tôi".
class MyAppointmentsViewModel extends ChangeNotifier {
  MyAppointmentsViewModel(this._repository);

  final AppointmentRepository _repository;
  StreamSubscription<List<AppointmentModel>>? _subscription;
  List<AppointmentModel> appointments = const [];
  bool isLoading = false;
  bool isCancelling = false;
  String? cancellingId;
  String? error;
  String? actionMessage;
  bool _disposed = false;

  void watch(String uid) {
    if (_disposed) return;
    isLoading = true;
    error = null;
    _safeNotify();
    _subscription?.cancel();
    _subscription = _repository.watchMyAppointments(uid).listen(
      (items) {
        if (_disposed) return;
        appointments = items;
        isLoading = false;
        error = null;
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

  /// Hàm thuần tính mức hoàn tiền dự kiến theo mốc 2 giờ trước giờ hẹn.
  RefundEstimate calculateExpectedRefund(
    AppointmentModel appointment, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final appointmentTime =
        parseAppointmentDateTime(appointment.date, appointment.timeSlot) ??
            reference;
    final until = appointmentTime.difference(reference);
    final isFreeCancel =
        until >= const Duration(hours: AppConstants.freeCancelBeforeHours);
    final retained = calculateRetainedAmount(
      paidAmount: appointment.paidAmount,
      totalPrice: appointment.totalPrice,
      untilAppointment: until,
    );
    final refund = calculateRefundAmount(
      paidAmount: appointment.paidAmount,
      totalPrice: appointment.totalPrice,
      untilAppointment: until,
    );
    return (
      isFreeCancel: isFreeCancel,
      retainedAmount: retained,
      refundAmount: refund,
      untilAppointment: until,
    );
  }

  /// Hủy lịch hẹn của khách, quản lý loading và thông báo kết quả/lỗi.
  Future<bool> cancelAppointment(AppointmentModel appointment) async {
    if (isCancelling || _disposed) return false;
    isCancelling = true;
    cancellingId = appointment.id;
    actionMessage = null;
    error = null;
    _safeNotify();
    try {
      await _repository.cancelByCustomer(appointment);
      if (!_disposed) {
        actionMessage = 'Đã hủy lịch ${appointment.bookingCode}.';
      }
      return true;
    } catch (exception) {
      if (!_disposed) {
        actionMessage =
            'Không thể hủy lịch: ${exception.toString().replaceFirst('Exception: ', '')}';
      }
      return false;
    } finally {
      if (!_disposed) {
        isCancelling = false;
        cancellingId = null;
        _safeNotify();
      }
    }
  }

  Future<void> cancel(AppointmentModel appointment) =>
      _repository.cancelByCustomer(appointment);

  Future<void> reschedule(
          AppointmentModel appointment, String date, String time) =>
      _repository.reschedule(appointment, date, time);

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
