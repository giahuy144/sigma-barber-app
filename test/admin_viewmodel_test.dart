import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/view_models/admin_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

AppointmentModel _appointment({
  required String id,
  required String bookingCode,
  required String status,
}) =>
    AppointmentModel(
      id: id,
      bookingCode: bookingCode,
      userId: 'u1',
      customerName: 'Khách Test',
      customerPhone: '0901234567',
      barberId: 'barber-1',
      barberName: 'Thợ Test',
      items: const [
        {
          'serviceId': 'svc-1',
          'name': 'Cắt tóc nam',
          'price': 180000,
          'durationMinutes': 45,
        },
      ],
      totalPrice: 180000,
      totalDurationMinutes: 45,
      paidAmount: 180000,
      remainingAmount: 0,
      date: '2026-12-28',
      timeSlot: '09:00',
      endTime: '09:45',
      slotIds: const ['slot-1'],
      paymentOption: 'full',
      status: status,
    );

void main() {
  test('tìm một phần mã đặt lịch trả kết quả ở mọi nhóm trạng thái', () async {
    final store = MockStore();
    for (final entry in const {
      'pending': 'DLPEND01',
      'confirmed': 'DLCONF01',
      'completed': 'DLDONE01',
      'cancelled': 'DLCANC01',
      'no_show': 'DLNOSHOW',
    }.entries) {
      final appointment = _appointment(
        id: entry.key,
        bookingCode: entry.value,
        status: entry.key,
      );
      store.appointments[appointment.id] = appointment;
    }

    final vm = AdminViewModel(MockAppointmentRepository(store));
    addTearDown(vm.dispose);
    vm.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(vm.appointments, hasLength(5));
    expect(vm.statusFilter, AdminStatusFilter.pending);
    expect(vm.visibleAppointments.map((e) => e.bookingCode), ['DLPEND01']);

    vm.setSearchQuery('dl');
    expect(
      vm.visibleAppointments.map((e) => e.bookingCode).toSet(),
      {'DLPEND01', 'DLCONF01', 'DLDONE01', 'DLCANC01', 'DLNOSHOW'},
    );

    vm.setSearchQuery('done');
    expect(vm.statusFilter, AdminStatusFilter.pending);
    expect(vm.visibleAppointments.map((e) => e.bookingCode), ['DLDONE01']);

    vm.setSearchQuery('DLCONF01');
    expect(vm.statusFilter, AdminStatusFilter.confirmed);
    expect(vm.visibleAppointments.map((e) => e.bookingCode), ['DLCONF01']);

    vm.clearSearch();
    expect(vm.visibleAppointments.map((e) => e.bookingCode), ['DLCONF01']);
  });
}
