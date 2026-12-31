import 'package:barber_shop_booking/core/utils/appointment_policy.dart';
import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/models/slot_model.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

AppointmentModel _appointment({
  required String id,
  required String status,
  required DateTime start,
  int totalPrice = 180000,
  int paidAmount = 180000,
  String refundStatus = 'none',
  int refundAmount = 0,
  int revenueAmount = 0,
}) {
  final hour = start.hour.toString().padLeft(2, '0');
  final minute = start.minute.toString().padLeft(2, '0');
  return AppointmentModel(
    id: id,
    bookingCode: 'SB$id',
    userId: 'u1',
    customerName: 'Khách Test',
    customerPhone: '0901234567',
    barberId: 'barber-1',
    barberName: 'Thợ Test',
    items: const [],
    totalPrice: totalPrice,
    totalDurationMinutes: 30,
    paidAmount: paidAmount,
    remainingAmount: totalPrice - paidAmount,
    date: AppointmentPolicy.formatDate(start),
    timeSlot: '$hour:$minute',
    endTime: '$hour:$minute',
    slotIds: ['slot-$id'],
    paymentOption: paidAmount == totalPrice ? 'full' : 'deposit_30',
    status: status,
    refundStatus: refundStatus,
    refundAmount: refundAmount,
    revenueAmount: revenueAmount,
  );
}

MockStore _storeWith(
  AppointmentModel appointment, {
  bool withSlot = true,
}) {
  final store = MockStore();
  store.appointments[appointment.id] = appointment;
  if (withSlot) {
    store.slots['slot-${appointment.id}'] = SlotModel(
      id: 'slot-${appointment.id}',
      date: appointment.date,
      timeSlot: appointment.timeSlot,
      barberId: appointment.barberId,
      appointmentId: appointment.id,
      userId: appointment.userId,
      status: 'booked',
    );
  }
  return store;
}

void main() {
  group('Mock cancelByCustomer', () {
    test('awaiting_payment bị hủy: 0, none, doanh thu 0, xóa slot', () async {
      final now = DateTime.now();
      final appointment = _appointment(
        id: 'a-wait',
        status: AppointmentPolicy.statusAwaitingPayment,
        start: now.add(const Duration(hours: 3)),
        paidAmount: 180000,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.cancelByCustomer(appointment);

      final saved = store.appointments['a-wait']!;
      expect(saved.status, AppointmentPolicy.statusCancelled);
      expect(saved.cancelledBy, 'customer');
      expect(saved.refundAmount, 0);
      expect(saved.refundStatus, AppointmentPolicy.refundNone);
      expect(saved.revenueAmount, 0);
      expect(store.slots, isEmpty);
    });

    test('hủy trước hơn 2 giờ hoàn 100%, doanh thu 0', () async {
      final now = DateTime.now();
      final appointment = _appointment(
        id: 'a-free',
        status: AppointmentPolicy.statusPending,
        start: now.add(const Duration(hours: 3)),
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.cancelByCustomer(appointment);

      final saved = store.appointments['a-free']!;
      expect(saved.refundAmount, 180000);
      expect(saved.refundStatus, AppointmentPolicy.refundPending);
      expect(saved.revenueAmount, 0);
      expect(store.slots, isEmpty);
    });

    test('hủy dưới 2 giờ giữ 30% làm tròn 1.000đ, ghi doanh thu', () async {
      final now = DateTime.now();
      final appointment = _appointment(
        id: 'a-late',
        status: AppointmentPolicy.statusConfirmed,
        start: now.add(const Duration(hours: 1)),
        totalPrice: 199000,
        paidAmount: 199000,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.cancelByCustomer(appointment);

      final saved = store.appointments['a-late']!;
      expect(saved.refundAmount, 139000);
      expect(saved.refundStatus, AppointmentPolicy.refundPending);
      expect(saved.revenueAmount, 60000);
      expect(store.slots, isEmpty);
    });

    test('chặn hủy ở trạng thái cuối', () async {
      final now = DateTime.now();
      final appointment = _appointment(
        id: 'a-done',
        status: AppointmentPolicy.statusCompleted,
        start: now.subtract(const Duration(hours: 1)),
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await expectLater(
        () => repo.cancelByCustomer(appointment),
        throwsA(isA<AppointmentException>()),
      );
      expect(store.appointments['a-done']!.status,
          AppointmentPolicy.statusCompleted);
      expect(store.slots, isNotEmpty);
    });
  });

  group('Mock reject', () {
    test('không nhận được tiền: không hoàn, doanh thu 0, xóa slot', () async {
      final appointment = _appointment(
        id: 'a-reject1',
        status: AppointmentPolicy.statusPending,
        start: DateTime.now().add(const Duration(hours: 3)),
        paidAmount: 100000,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.reject(
        'a-reject1',
        AppointmentPolicy.defaultRejectNoPayment,
      );

      final saved = store.appointments['a-reject1']!;
      expect(saved.status, AppointmentPolicy.statusCancelled);
      expect(saved.cancelledBy, 'admin');
      expect(saved.cancelReason, AppointmentPolicy.defaultRejectNoPayment);
      expect(saved.refundAmount, 0);
      expect(saved.refundStatus, AppointmentPolicy.refundNone);
      expect(saved.revenueAmount, 0);
      expect(store.slots, isEmpty);
    });

    test('lỗi tiệm: hoàn 100%, lưu lý do sạch, doanh thu 0', () async {
      final appointment = _appointment(
        id: 'a-reject2',
        status: AppointmentPolicy.statusPending,
        start: DateTime.now().add(const Duration(hours: 3)),
        paidAmount: 100000,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.reject(
        'a-reject2',
        AppointmentPolicy.encodeRejectReason(
          shopFault: true,
          detail: AppointmentPolicy.defaultRejectShopFault,
        ),
      );

      final saved = store.appointments['a-reject2']!;
      expect(saved.status, AppointmentPolicy.statusCancelled);
      expect(saved.cancelReason, AppointmentPolicy.defaultRejectShopFault);
      expect(saved.refundAmount, 100000);
      expect(saved.refundStatus, AppointmentPolicy.refundPending);
      expect(saved.revenueAmount, 0);
      expect(store.slots, isEmpty);
    });

    test('chặn từ chối lịch không còn chờ xác nhận', () async {
      final appointment = _appointment(
        id: 'a-reject3',
        status: AppointmentPolicy.statusConfirmed,
        start: DateTime.now().add(const Duration(hours: 3)),
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await expectLater(
        () => repo.reject('a-reject3', 'Không nhận được tiền'),
        throwsA(isA<AppointmentException>()),
      );
      expect(store.appointments['a-reject3']!.status,
          AppointmentPolicy.statusConfirmed);
    });
  });

  group('Mock confirm/complete/markRefunded', () {
    test('confirm chỉ cho pending; complete chỉ cho confirmed', () async {
      final future = DateTime.now().add(const Duration(hours: 3));
      final pending = _appointment(
        id: 'a-confirm',
        status: AppointmentPolicy.statusPending,
        start: future,
      );
      final confirmed = _appointment(
        id: 'a-complete',
        status: AppointmentPolicy.statusConfirmed,
        start: future,
      );
      final stillPending = _appointment(
        id: 'a-complete-pending',
        status: AppointmentPolicy.statusPending,
        start: future,
      );
      final store = MockStore()
        ..appointments[pending.id] = pending
        ..appointments[confirmed.id] = confirmed
        ..appointments[stillPending.id] = stillPending;
      final repo = MockAppointmentRepository(store);

      await repo.confirm('a-confirm');
      expect(store.appointments['a-confirm']!.status,
          AppointmentPolicy.statusConfirmed);
      await expectLater(
        () => repo.confirm('a-confirm'),
        throwsA(isA<AppointmentException>()),
      );
      await repo.complete('a-complete');
      final completed = store.appointments['a-complete']!;
      expect(completed.status, AppointmentPolicy.statusCompleted);
      expect(completed.revenueAmount, 180000);
      expect(completed.checkedInAt, isNotNull);
      await expectLater(
        () => repo.complete('a-complete'),
        throwsA(isA<AppointmentException>()),
      );
      await expectLater(
        () => repo.complete('a-complete-pending'),
        throwsA(isA<AppointmentException>()),
      );
    });

    test('markRefunded chỉ cho cancelled + refund_pending + tiền > 0',
        () async {
      final future = DateTime.now().add(const Duration(hours: 3));
      final ok = _appointment(
        id: 'a-refund-ok',
        status: AppointmentPolicy.statusCancelled,
        start: future,
        refundStatus: AppointmentPolicy.refundPending,
        refundAmount: 50000,
      );
      final wrongStatus = _appointment(
        id: 'a-refund-status',
        status: AppointmentPolicy.statusPending,
        start: future,
        refundStatus: AppointmentPolicy.refundPending,
        refundAmount: 50000,
      );
      final wrongRefund = _appointment(
        id: 'a-refund-none',
        status: AppointmentPolicy.statusCancelled,
        start: future,
        refundStatus: AppointmentPolicy.refundNone,
        refundAmount: 0,
      );
      final store = MockStore()
        ..appointments[ok.id] = ok
        ..appointments[wrongStatus.id] = wrongStatus
        ..appointments[wrongRefund.id] = wrongRefund;
      final repo = MockAppointmentRepository(store);

      await repo.markRefunded('a-refund-ok');
      expect(store.appointments['a-refund-ok']!.refundStatus,
          AppointmentPolicy.refunded);
      await expectLater(
        () => repo.markRefunded('a-refund-ok'),
        throwsA(isA<AppointmentException>()),
      );
      await expectLater(
        () => repo.markRefunded('a-refund-status'),
        throwsA(isA<AppointmentException>()),
      );
      await expectLater(
        () => repo.markRefunded('a-refund-none'),
        throwsA(isA<AppointmentException>()),
      );
    });
  });

  group('Mock markNoShow', () {
    test('trước giờ hẹn 15 phút bị chặn', () async {
      final start = DateTime.now().add(const Duration(minutes: 5));
      final appointment = _appointment(
        id: 'a-early',
        status: AppointmentPolicy.statusConfirmed,
        start: start,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await expectLater(
        () => repo.markNoShow('a-early'),
        throwsA(isA<AppointmentException>()),
      );
      expect(store.appointments['a-early']!.status,
          AppointmentPolicy.statusConfirmed);
      expect(store.slots, isNotEmpty);
    });

    test('quá giờ hẹn 15 phút: ghi tiền giữ lại, hoàn phần dư, xóa slot',
        () async {
      final start = DateTime.now().subtract(const Duration(hours: 1));
      final appointment = _appointment(
        id: 'a-noshow',
        status: AppointmentPolicy.statusConfirmed,
        start: start,
        totalPrice: 199000,
        paidAmount: 199000,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await repo.markNoShow('a-noshow');

      final saved = store.appointments['a-noshow']!;
      expect(saved.status, AppointmentPolicy.statusNoShow);
      expect(saved.refundAmount, 139000);
      expect(saved.refundStatus, AppointmentPolicy.refundPending);
      expect(saved.revenueAmount, 60000);
      expect(store.slots, isEmpty);
    });

    test('chặn khách vắng từ trạng thái không phải confirmed', () async {
      final start = DateTime.now().subtract(const Duration(hours: 1));
      final appointment = _appointment(
        id: 'a-noshow-pending',
        status: AppointmentPolicy.statusPending,
        start: start,
      );
      final store = _storeWith(appointment);
      final repo = MockAppointmentRepository(store);

      await expectLater(
        () => repo.markNoShow('a-noshow-pending'),
        throwsA(isA<AppointmentException>()),
      );
      expect(store.appointments['a-noshow-pending']!.status,
          AppointmentPolicy.statusPending);
    });
  });
}
