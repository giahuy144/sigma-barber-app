import 'package:flutter_test/flutter_test.dart';

import 'package:barber_shop_booking/core/utils/pricing_utils.dart';
import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/models/slot_model.dart';
import 'package:barber_shop_booking/data/models/user_model.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/view_models/booking_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const customer = UserModel(
    uid: 'customer-1',
    fullName: 'Nguyen Van A',
    phone: '0901234567',
    email: 'customer@example.com',
  );

  test('mock auth signs in seeded customer and admin accounts', () async {
    final auth = MockAuthRepository();
    final user = await auth.signIn('khach@test.com', '123456');
    expect(user.uid, 'u1');
    expect(await auth.isAdmin(user.uid), isFalse);

    final admin = await auth.signIn('admin@test.com', '123456');
    expect(admin.uid, 'admin');
    expect(await auth.isAdmin(admin.uid), isTrue);
  });

  test('loads catalog services and creates a hold then confirms transfer',
      () async {
    final store = MockStore();
    final bookingRepo = MockBookingRepository(store);
    final vm = BookingViewModel(MockSalonRepository(), bookingRepo);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.services.any((s) => s.id == 'svc-cut'), isTrue);
    expect(vm.barbers.any((b) => b.id == 'barber-nam'), isTrue);

    vm.toggleService('svc-cut');
    vm.selectBarber('barber-nam');
    vm.selectDate(DateTime.now().add(const Duration(days: 1)));
    vm.selectTime('09:00');
    vm.selectPaymentOption(kPaymentOptionFull);

    expect(vm.totalPrice, 180000);
    expect(vm.totalMinutes, 45);
    expect(vm.requiredSlots, 2);

    final id = await vm.createHold(
      user: customer,
      fullName: customer.fullName,
      phone: customer.phone,
      email: customer.email,
    );
    expect(id, isNotNull);
    final hold = store.appointments[id]!;
    expect(hold.status, 'awaiting_payment');
    expect(hold.slotIds, [
      '${hold.date}_0900_barber-nam',
      '${hold.date}_0930_barber-nam',
    ]);

    await bookingRepo.confirmTransfer(id!);
    expect(store.appointments[id]!.status, 'pending');
    expect(
      store.slots.values
          .where((s) => s.appointmentId == id)
          .every((s) => s.status == 'booked'),
      isTrue,
    );
  });

  test('rejects overlapping hold when slot is already busy', () async {
    final store = MockStore();
    final bookingRepo = MockBookingRepository(store);
    final first = BookingViewModel(MockSalonRepository(), bookingRepo);
    final second = BookingViewModel(MockSalonRepository(), bookingRepo);
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    await first.load();
    await second.load();
    final bookingDate = DateTime.now().add(const Duration(days: 1));

    for (final vm in [first, second]) {
      vm.toggleService('svc-cut');
      vm.selectBarber('barber-nam');
      vm.selectDate(bookingDate);
      vm.selectPaymentOption(kPaymentOptionFull);
    }

    first.selectTime('09:00');
    second.selectTime('09:30');

    expect(
      await first.createHold(
        user: customer,
        fullName: customer.fullName,
        phone: customer.phone,
      ),
      isNotNull,
    );
    expect(
      await second.createHold(
        user: const UserModel(
          uid: 'customer-2',
          fullName: 'Nguyen Van B',
          phone: '0901234568',
          email: 'customer2@example.com',
        ),
        fullName: 'Nguyen Van B',
        phone: '0901234568',
      ),
      isNull,
    );
    expect(second.slotTaken || second.error != null, isTrue);
  });

  test('dye quote request can be offered and accepted into confirmed slots',
      () async {
    final store = MockStore();
    final bookingRepo = MockBookingRepository(store);
    final appointmentRepo = MockAppointmentRepository(store);
    final date = _dateString(DateTime.now().add(const Duration(days: 2)));

    final draft = AppointmentModel(
      bookingCode: 'DLQUOTE1',
      userId: customer.uid,
      customerName: customer.fullName,
      customerPhone: customer.phone,
      barberId: 'barber-nam',
      barberName: 'Hoàng Nam',
      items: const [
        {
          'serviceId': 'svc-color',
          'name': 'Nhuộm tóc',
          'price': 0,
          'durationMinutes': 0,
        },
      ],
      totalPrice: 0,
      totalDurationMinutes: 0,
      paidAmount: 0,
      remainingAmount: 0,
      date: date,
      timeSlot: '10:00',
      endTime: '10:00',
      slotIds: const [],
      paymentOption: 'pay_at_shop',
      status: 'awaiting_quote',
      customerNote: 'Tóc đã nhuộm đen',
    );

    final requestId = await bookingRepo.createQuoteRequest(draft);
    await appointmentRepo.offerDyeQuote(
      requestId,
      bleachPasses: 2,
      totalPrice: 950000,
      durationMinutes: 120,
      notes: 'Cần kiểm tra nền tóc trực tiếp.',
    );
    expect(store.appointments[requestId]!.status, 'quote_offered');

    final conflictId = '${date}_1000_barber-nam';
    store.slots[conflictId] = SlotModel(
      id: conflictId,
      date: date,
      timeSlot: '10:00',
      barberId: 'barber-nam',
      appointmentId: 'other-booking',
      userId: 'customer-2',
      status: 'booked',
    );
    await expectLater(
      bookingRepo.acceptDyeQuote(
        requestId,
        openTime: '09:00',
        closeTime: '19:00',
      ),
      throwsA(isA<Exception>()),
    );

    store.slots.clear();
    await bookingRepo.acceptDyeQuote(
      requestId,
      openTime: '09:00',
      closeTime: '19:00',
    );
    final confirmed = store.appointments[requestId]!;
    expect(confirmed.status, 'confirmed');
    expect(confirmed.totalPrice, 950000);
    expect(confirmed.totalDurationMinutes, 120);
    expect(confirmed.endTime, '12:00');
    expect(confirmed.slotIds, hasLength(4));
  });
}

String _dateString(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
