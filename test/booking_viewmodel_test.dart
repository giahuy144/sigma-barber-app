import 'package:flutter_test/flutter_test.dart';

import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/models/slot_model.dart';
import 'package:barber_shop_booking/data/models/user_model.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/view_models/booking_viewmodel.dart';

void main() {
  const customer = UserModel(
    uid: 'customer-1',
    fullName: 'Nguyen Van A',
    phone: '0901234567',
    email: 'customer@example.com',
  );

  test('provides a reusable seeded customer account for demos', () async {
    final auth = MockAuthRepository();
    final user = await auth.signIn('demo@sigmabarber.vn', 'demo123');

    expect(user.uid, 'demo-customer');
    expect(user.fullName, 'Khách Demo');
    expect(await auth.isAdmin(user.uid), isFalse);
  });

  test('offers restoration and bookable consultation-based dye service',
      () async {
    final viewModel = BookingViewModel(
      bookingRepository: MockBookingRepository(MockStore()),
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    expect(
      viewModel.services.map((service) => service.name),
      contains('Phục hồi tóc chuyên sâu'),
    );
    expect(viewModel.services.any((service) => service.id == 's04'), isTrue);
    expect(
      viewModel.services
          .singleWhere((service) => service.id == 's05')
          .requiresConsultation,
      isTrue,
    );
    expect(
      viewModel.services.map((service) => service.name),
      isNot(contains('Nhuộm màu xu hướng')),
    );
    expect(
      viewModel.services.map((service) => service.name),
      isNot(contains('Tư vấn nhuộm & tẩy tóc')),
    );
  });

  test('creates a no-deposit hold and confirms it without online payment',
      () async {
    final store = MockStore();
    final repository = MockBookingRepository(store);
    final viewModel = BookingViewModel(
      bookingRepository: repository,
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    viewModel.selectDate(DateTime.now().add(const Duration(days: 1)));
    viewModel.toggleService('s01', true);
    viewModel.selectTime('09:15');

    expect(viewModel.totalPrice, 100000);
    expect(viewModel.totalDurationMinutes, 45);
    expect(viewModel.availableTimeSlots, contains('09:15'));

    final appointmentId = await viewModel.submitBooking();
    expect(appointmentId, isNotNull);
    final hold = store.appointments[appointmentId]!;
    expect(hold.status, 'awaiting_confirmation');
    expect(hold.paymentOption, 'pay_at_shop');
    expect(hold.paidAmount, 0);
    expect(hold.remainingAmount, 100000);
    expect(hold.timeSlot, '09:15');
    expect(hold.endTime, '10:00');
    expect(hold.slotIds, [
      '${hold.date}_0915_b01',
      '${hold.date}_0930_b01',
      '${hold.date}_0945_b01',
    ]);

    await repository.confirmBooking(appointmentId!);
    expect(store.appointments[appointmentId]!.status, 'pending');
    expect(store.appointments[appointmentId]!.paidAmount, 0);
  });

  test('expires a hold and releases its slot instead of confirming it',
      () async {
    final store = MockStore();
    final repository = MockBookingRepository(store);
    final viewModel = BookingViewModel(
      bookingRepository: repository,
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    viewModel.selectDate(DateTime.now().add(const Duration(days: 1)));
    viewModel.toggleService('s01', true);
    viewModel.selectTime('09:00');
    final appointmentId = await viewModel.submitBooking();
    expect(appointmentId, isNotNull);

    store.update(
      appointmentId!,
      (appointment) => appointment.copyWith(
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      ),
    );
    await expectLater(
      repository.confirmBooking(appointmentId),
      throwsA(isA<StateError>()),
    );
    expect(store.appointments[appointmentId]!.status, 'expired');
    expect(store.slots, isEmpty);
  });

  test('limits each customer to two active bookings including live holds',
      () async {
    final store = MockStore();
    final repository = MockBookingRepository(store);
    final viewModel = BookingViewModel(
      bookingRepository: repository,
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    viewModel.selectDate(DateTime.now().add(const Duration(days: 1)));
    viewModel.toggleService('s01', true);
    viewModel.selectTime('09:00');
    final firstId = await viewModel.submitBooking();
    expect(firstId, isNotNull);
    await repository.confirmBooking(firstId!);

    viewModel.selectTime('10:00');
    final secondId = await viewModel.submitBooking();
    expect(secondId, isNotNull);

    viewModel.selectTime('11:00');
    expect(await viewModel.submitBooking(), isNull);
    expect(viewModel.error, contains('tối đa 2 lịch'));
  });

  test('rejects a second hold when a flexible slot overlaps', () async {
    final store = MockStore();
    final repository = MockBookingRepository(store);
    final first = BookingViewModel(
      bookingRepository: repository,
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    final second = BookingViewModel(
      bookingRepository: repository,
      salonRepository: MockSalonRepository(),
      user: const UserModel(
        uid: 'customer-2',
        fullName: 'Nguyen Van B',
        phone: '0901234568',
        email: 'customer2@example.com',
      ),
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    await first.load();
    await second.load();
    final bookingDate = DateTime.now().add(const Duration(days: 1));
    first.selectDate(bookingDate);
    second.selectDate(bookingDate);
    first.toggleService('s01', true);
    second.toggleService('s01', true);
    first.selectTime('09:00');
    second.selectTime('09:15');

    expect(await first.submitBooking(), isNotNull);
    expect(await second.submitBooking(), isNull);
    expect(second.error, 'Ô giờ vừa có người giữ');
  });

  test(
      'dye request gets a quote, then reserves the exact duration on acceptance',
      () async {
    final store = MockStore();
    final bookingRepository = MockBookingRepository(store);
    final viewModel = BookingViewModel(
      bookingRepository: bookingRepository,
      salonRepository: MockSalonRepository(),
      user: customer,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    viewModel.selectDate(DateTime.now().add(const Duration(days: 2)));
    viewModel.toggleService('s05', true);
    viewModel.setCustomerNote('Tóc đã nhuộm đen, muốn lên màu nâu lạnh.');
    expect(viewModel.isQuoteRequest, isTrue);
    expect(viewModel.totalDurationMinutes, 0);
    expect(viewModel.availableTimeSlots, contains('10:15'));
    viewModel.selectTime('10:15');

    final requestId = await viewModel.submitBooking();
    expect(requestId, isNotNull);
    final request = store.appointments[requestId]!;
    expect(request.status, 'awaiting_quote');
    expect(request.customerNote, contains('nhuộm đen'));
    expect(request.slotIds, isEmpty);
    expect(store.slots, isEmpty);

    final appointmentRepository = MockAppointmentRepository(store);
    await appointmentRepository.offerDyeQuote(
      requestId!,
      bleachPasses: 2,
      totalPrice: 950000,
      durationMinutes: 180,
      notes: 'Cần kiểm tra nền tóc trực tiếp.',
    );
    expect(store.appointments[requestId]!.status, 'quote_offered');

    final requestedSlotId = '${request.date}_1015_b01';
    store.slots[requestedSlotId] = SlotModel(
      id: requestedSlotId,
      date: request.date,
      timeSlot: '10:15',
      barberId: 'b01',
      appointmentId: 'other-booking',
      userId: 'customer-2',
      status: 'booked',
    );
    await expectLater(
      bookingRepository.acceptDyeQuote(
        requestId,
        openTime: '09:00',
        closeTime: '19:00',
      ),
      throwsA(isA<Exception>()),
    );
    expect(store.appointments[requestId]!.status, 'quote_offered');
    expect(
      store.slots.values.where((slot) => slot.appointmentId == requestId),
      isEmpty,
    );

    store.slots.clear();
    await bookingRepository.acceptDyeQuote(
      requestId,
      openTime: '09:00',
      closeTime: '19:00',
    );
    final confirmed = store.appointments[requestId]!;
    expect(confirmed.status, 'confirmed');
    expect(confirmed.totalPrice, 950000);
    expect(confirmed.totalDurationMinutes, 180);
    expect(confirmed.endTime, '13:15');
    expect(confirmed.slotIds, hasLength(12));
    expect(
      store.slots.values.where((slot) => slot.appointmentId == requestId),
      hasLength(12),
    );
  });

  test('cancels without a fee and releases the booked slot', () async {
    final appointmentTime = DateTime.now().add(const Duration(minutes: 90));
    final date = _dateString(appointmentTime);
    final time = _timeString(appointmentTime);
    const appointmentId = 'appointment-1';
    final slotId = '${date}_${time.replaceAll(':', '')}_b01';
    final store = MockStore();
    final appointment = AppointmentModel(
      id: appointmentId,
      bookingCode: 'DLABC234',
      userId: customer.uid,
      customerName: customer.fullName,
      customerPhone: customer.phone,
      barberId: 'b01',
      barberName: 'Thợ Nam',
      items: const [],
      totalPrice: 150000,
      totalDurationMinutes: 60,
      paidAmount: 0,
      remainingAmount: 150000,
      date: date,
      timeSlot: time,
      endTime: '12:00',
      slotIds: [slotId],
      paymentOption: 'pay_at_shop',
      status: 'pending',
    );
    store.appointments[appointmentId] = appointment;
    store.slots[slotId] = SlotModel(
      id: slotId,
      date: date,
      timeSlot: time,
      barberId: 'b01',
      appointmentId: appointmentId,
      userId: customer.uid,
      status: 'booked',
    );

    await MockAppointmentRepository(store).cancelByCustomer(appointment);

    final cancelled = store.appointments[appointmentId]!;
    expect(cancelled.status, 'cancelled');
    expect(cancelled.refundAmount, 0);
    expect(cancelled.refundStatus, 'none');
    expect(cancelled.revenueAmount, 0);
    expect(store.slots, isEmpty);
  });

  test('prevents cancelling a booking after its start time', () async {
    final appointmentTime = DateTime.now().subtract(const Duration(minutes: 1));
    final date = _dateString(appointmentTime);
    final time = _timeString(appointmentTime);
    const appointmentId = 'appointment-past';
    final slotId = '${date}_${time.replaceAll(':', '')}_b01';
    final store = MockStore();
    final appointment = AppointmentModel(
      id: appointmentId,
      bookingCode: 'DLABC235',
      userId: customer.uid,
      customerName: customer.fullName,
      customerPhone: customer.phone,
      barberId: 'b01',
      barberName: 'Thợ Nam',
      items: const [],
      totalPrice: 150000,
      totalDurationMinutes: 60,
      paidAmount: 0,
      remainingAmount: 150000,
      date: date,
      timeSlot: time,
      endTime: '12:00',
      slotIds: [slotId],
      paymentOption: 'pay_at_shop',
      status: 'confirmed',
    );
    store.appointments[appointmentId] = appointment;
    store.slots[slotId] = SlotModel(
      id: slotId,
      date: date,
      timeSlot: time,
      barberId: 'b01',
      appointmentId: appointmentId,
      userId: customer.uid,
      status: 'booked',
    );

    await expectLater(
      MockAppointmentRepository(store).cancelByCustomer(appointment),
      throwsA(isA<StateError>()),
    );
    expect(store.appointments[appointmentId]!.status, 'confirmed');
    expect(store.slots, contains(slotId));
  });
}

String _dateString(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _timeString(DateTime date) => '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';
