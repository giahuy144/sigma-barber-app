import 'package:barber_shop_booking/core/utils/appointment_policy.dart';
import 'package:barber_shop_booking/core/utils/format_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppointmentPolicy.customerCancel', () {
    final now = DateTime(2026, 12, 31, 10, 0);
    final freeStart = DateTime(2026, 12, 31, 12, 0);
    final lateStart = DateTime(2026, 12, 31, 11, 59);

    test('awaiting_payment bị hủy luôn trả 0, none, doanh thu 0', () {
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusAwaitingPayment,
        totalPrice: 180000,
        paidAmount: 180000,
        appointmentStart: freeStart,
        now: now,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 0,
          refundStatus: AppointmentPolicy.refundNone,
          revenueAmount: 0,
        ),
      );
    });

    test('hủy trước đúng 2 giờ hoàn 100% paidAmount, doanh thu 0', () {
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusPending,
        totalPrice: 180000,
        paidAmount: 180000,
        appointmentStart: freeStart,
        now: now,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 180000,
          refundStatus: AppointmentPolicy.refundPending,
          revenueAmount: 0,
        ),
      );
    });

    test('hủy trước hơn 2 giờ hoàn 100% paidAmount', () {
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusConfirmed,
        totalPrice: 180000,
        paidAmount: 54000,
        appointmentStart: DateTime(2026, 12, 31, 12, 1),
        now: now,
      );
      expect(outcome.refundAmount, 54000);
      expect(outcome.refundStatus, AppointmentPolicy.refundPending);
      expect(outcome.revenueAmount, 0);
    });

    test('hủy dưới 2 giờ giữ 30% totalPrice làm tròn 1.000đ', () {
      // 199.000 * 30% = 59.700 -> làm tròn 60.000.
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusConfirmed,
        totalPrice: 199000,
        paidAmount: 199000,
        appointmentStart: lateStart,
        now: now,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 139000,
          refundStatus: AppointmentPolicy.refundPending,
          revenueAmount: 60000,
        ),
      );
    });

    test('hủy dưới 2 giờ chỉ giữ tối đa bằng paidAmount', () {
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusPending,
        totalPrice: 180000,
        paidAmount: 30000,
        appointmentStart: lateStart,
        now: now,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 0,
          refundStatus: AppointmentPolicy.refundNone,
          revenueAmount: 30000,
        ),
      );
    });

    test('đơn chưa thanh toán không phát sinh hoàn tiền', () {
      final outcome = AppointmentPolicy.customerCancel(
        status: AppointmentPolicy.statusPending,
        totalPrice: 180000,
        paidAmount: 0,
        appointmentStart: lateStart,
        now: now,
      );
      expect(outcome.refundAmount, 0);
      expect(outcome.refundStatus, AppointmentPolicy.refundNone);
      expect(outcome.revenueAmount, 0);
    });

    test('chặn hủy ở trạng thái không hợp lệ', () {
      for (final status in [
        AppointmentPolicy.statusCompleted,
        AppointmentPolicy.statusCancelled,
        AppointmentPolicy.statusNoShow,
        'expired',
      ]) {
        expect(
          () => AppointmentPolicy.customerCancel(
            status: status,
            totalPrice: 180000,
            paidAmount: 180000,
            appointmentStart: freeStart,
            now: now,
          ),
          throwsA(isA<AppointmentException>()),
        );
      }
    });
  });

  group('AppointmentPolicy.adminReject', () {
    test('không nhận được tiền: không hoàn, doanh thu 0', () {
      final outcome = AppointmentPolicy.adminReject(
        paidAmount: 180000,
        reason: AppointmentPolicy.defaultRejectNoPayment,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 0,
          refundStatus: AppointmentPolicy.refundNone,
          revenueAmount: 0,
        ),
      );
    });

    test('lỗi tiệm: hoàn 100% paidAmount, doanh thu 0', () {
      final reason = AppointmentPolicy.encodeRejectReason(
        shopFault: true,
        detail: AppointmentPolicy.defaultRejectShopFault,
      );
      final outcome = AppointmentPolicy.adminReject(
        paidAmount: 180000,
        reason: reason,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 180000,
          refundStatus: AppointmentPolicy.refundPending,
          revenueAmount: 0,
        ),
      );
    });

    test('lỗi tiệm nhưng chưa thanh toán: không hoàn', () {
      final reason = AppointmentPolicy.encodeRejectReason(
        shopFault: true,
        detail: AppointmentPolicy.defaultRejectShopFault,
      );
      final outcome = AppointmentPolicy.adminReject(
        paidAmount: 0,
        reason: reason,
      );
      expect(outcome.refundAmount, 0);
      expect(outcome.refundStatus, AppointmentPolicy.refundNone);
      expect(outcome.revenueAmount, 0);
    });

    test('bắt buộc có lý do', () {
      expect(
        () => AppointmentPolicy.adminReject(paidAmount: 180000, reason: ''),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.adminReject(
          paidAmount: 180000,
          reason: AppointmentPolicy.shopFaultPrefix,
        ),
        throwsA(isA<AppointmentException>()),
      );
    });

    test('mã hoá, nhận diện và làm sạch lý do lỗi tiệm', () {
      final encoded = AppointmentPolicy.encodeRejectReason(
        shopFault: true,
        detail: 'Thợ bận đột xuất',
      );
      expect(encoded, '[shop_fault] Thợ bận đột xuất');
      expect(AppointmentPolicy.isShopFaultReason(encoded), isTrue);
      expect(AppointmentPolicy.cleanRejectReason(encoded), 'Thợ bận đột xuất');

      expect(AppointmentPolicy.isShopFaultReason('Khách đổi ý'), isFalse);
      expect(
        AppointmentPolicy.encodeRejectReason(
          shopFault: false,
          detail: 'Khách đổi ý',
        ),
        'Khách đổi ý',
      );
      expect(
          () => AppointmentPolicy.encodeRejectReason(
                shopFault: true,
                detail: '   ',
              ),
          throwsA(isA<AppointmentException>()));
    });
  });

  group('AppointmentPolicy.noShow', () {
    test('trả đủ 100%: giữ 30% làm tròn 1.000đ, hoàn phần còn lại', () {
      final outcome = AppointmentPolicy.noShow(
        totalPrice: 199000,
        paidAmount: 199000,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 139000,
          refundStatus: AppointmentPolicy.refundPending,
          revenueAmount: 60000,
        ),
      );
    });

    test('cọc 30%: giữ toàn bộ tiền cọc, không hoàn', () {
      final outcome = AppointmentPolicy.noShow(
        totalPrice: 180000,
        paidAmount: 54000,
      );
      expect(
        outcome,
        const RefundOutcome(
          refundAmount: 0,
          refundStatus: AppointmentPolicy.refundNone,
          revenueAmount: 54000,
        ),
      );
    });

    test('chưa thanh toán: 0, none, doanh thu 0', () {
      final outcome = AppointmentPolicy.noShow(
        totalPrice: 180000,
        paidAmount: 0,
      );
      expect(outcome.refundAmount, 0);
      expect(outcome.refundStatus, AppointmentPolicy.refundNone);
      expect(outcome.revenueAmount, 0);
    });
  });

  test('AppointmentPolicy.completionRevenue trả totalPrice, không âm', () {
    expect(AppointmentPolicy.completionRevenue(180000), 180000);
    expect(AppointmentPolicy.completionRevenue(0), 0);
    expect(AppointmentPolicy.completionRevenue(-1), 0);
  });

  group('Chuyển trạng thái hợp lệ', () {
    test('confirm chỉ cho phép từ pending', () {
      expect(
        () => AppointmentPolicy.ensureCanConfirm(
          AppointmentPolicy.statusPending,
        ),
        returnsNormally,
      );
      for (final status in [
        AppointmentPolicy.statusAwaitingPayment,
        AppointmentPolicy.statusConfirmed,
        AppointmentPolicy.statusCompleted,
        AppointmentPolicy.statusCancelled,
        AppointmentPolicy.statusNoShow,
      ]) {
        expect(
          () => AppointmentPolicy.ensureCanConfirm(status),
          throwsA(isA<AppointmentException>()),
        );
      }
    });

    test('reject chỉ cho phép từ pending', () {
      expect(
        () => AppointmentPolicy.ensureCanReject(
          AppointmentPolicy.statusPending,
        ),
        returnsNormally,
      );
      for (final status in [
        AppointmentPolicy.statusAwaitingPayment,
        AppointmentPolicy.statusConfirmed,
        AppointmentPolicy.statusCompleted,
        AppointmentPolicy.statusCancelled,
        AppointmentPolicy.statusNoShow,
      ]) {
        expect(
          () => AppointmentPolicy.ensureCanReject(status),
          throwsA(isA<AppointmentException>()),
        );
      }
    });

    test('complete chỉ cho phép từ confirmed', () {
      expect(
        () => AppointmentPolicy.ensureCanComplete(
          AppointmentPolicy.statusConfirmed,
        ),
        returnsNormally,
      );
      for (final status in [
        AppointmentPolicy.statusAwaitingPayment,
        AppointmentPolicy.statusPending,
        AppointmentPolicy.statusCompleted,
        AppointmentPolicy.statusCancelled,
        AppointmentPolicy.statusNoShow,
      ]) {
        expect(
          () => AppointmentPolicy.ensureCanComplete(status),
          throwsA(isA<AppointmentException>()),
        );
      }
    });

    test('khách vắng chỉ cho phép từ confirmed và sau giờ hẹn 15 phút', () {
      final start = DateTime(2026, 12, 31, 10, 0);
      expect(
        () => AppointmentPolicy.ensureCanMarkNoShow(
          status: AppointmentPolicy.statusConfirmed,
          appointmentStart: start,
          now: start.add(const Duration(minutes: 14, seconds: 59)),
        ),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkNoShow(
          status: AppointmentPolicy.statusConfirmed,
          appointmentStart: start,
          now: start.add(const Duration(minutes: 15)),
        ),
        returnsNormally,
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkNoShow(
          status: AppointmentPolicy.statusConfirmed,
          appointmentStart: start,
          now: start.add(const Duration(minutes: 16)),
        ),
        returnsNormally,
      );
      for (final status in [
        AppointmentPolicy.statusPending,
        AppointmentPolicy.statusCancelled,
        AppointmentPolicy.statusCompleted,
        AppointmentPolicy.statusNoShow,
      ]) {
        expect(
          () => AppointmentPolicy.ensureCanMarkNoShow(
            status: status,
            appointmentStart: start,
            now: start.add(const Duration(hours: 1)),
          ),
          throwsA(isA<AppointmentException>()),
        );
      }
    });

    test('markRefunded chỉ cho đơn cancelled đang chờ hoàn tiền dương', () {
      expect(
        () => AppointmentPolicy.ensureCanMarkRefunded(
          status: AppointmentPolicy.statusCancelled,
          refundStatus: AppointmentPolicy.refundPending,
          refundAmount: 180000,
        ),
        returnsNormally,
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkRefunded(
          status: AppointmentPolicy.statusCompleted,
          refundStatus: AppointmentPolicy.refundPending,
          refundAmount: 180000,
        ),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkRefunded(
          status: AppointmentPolicy.statusCancelled,
          refundStatus: AppointmentPolicy.refundNone,
          refundAmount: 180000,
        ),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkRefunded(
          status: AppointmentPolicy.statusCancelled,
          refundStatus: AppointmentPolicy.refunded,
          refundAmount: 180000,
        ),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.ensureCanMarkRefunded(
          status: AppointmentPolicy.statusCancelled,
          refundStatus: AppointmentPolicy.refundPending,
          refundAmount: 0,
        ),
        throwsA(isA<AppointmentException>()),
      );
    });
  });

  group('Ngày giờ hẹn và tương thích format_utils', () {
    test('appointmentStart ghép ngày giờ hợp lệ, chặn dữ liệu sai', () {
      expect(
        AppointmentPolicy.appointmentStart('2026-12-31', '09:30'),
        DateTime(2026, 12, 31, 9, 30),
      );
      expect(
        () => AppointmentPolicy.appointmentStart('2026-02-30', '09:30'),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.appointmentStart('2026-12-31', '09:60'),
        throwsA(isA<AppointmentException>()),
      );
      expect(
        () => AppointmentPolicy.appointmentStart('31-12-2026', '09:30'),
        throwsA(isA<AppointmentException>()),
      );
    });

    test('calculateRetainedAmount dùng chung cách làm tròn 1.000đ', () {
      expect(
        calculateRetainedAmount(
          paidAmount: 199000,
          totalPrice: 199000,
          untilAppointment: const Duration(minutes: 30),
        ),
        60000,
      );
      expect(
        calculateRetainedAmount(
          paidAmount: 199000,
          totalPrice: 199000,
          untilAppointment: const Duration(hours: 2),
        ),
        0,
      );
    });
  });
}
