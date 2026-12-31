import 'package:barber_shop_booking/core/theme/app_theme.dart';
import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/repositories/appointment_repository.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/views/admin/admin_dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

AppointmentModel _appointment({
  required String id,
  required String bookingCode,
  required String status,
  String paymentOption = 'deposit_30',
  int totalPrice = 180000,
  int paidAmount = 54000,
  int remainingAmount = 126000,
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
      totalPrice: totalPrice,
      totalDurationMinutes: 45,
      paidAmount: paidAmount,
      remainingAmount: remainingAmount,
      date: '2026-12-28',
      timeSlot: '09:00',
      endTime: '09:45',
      slotIds: const ['slot-1'],
      paymentOption: paymentOption,
      status: status,
    );

Future<void> _pumpAdmin(
  WidgetTester tester,
  AppointmentRepository repository, {
  Size size = const Size(1440, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    Provider<AppointmentRepository>.value(
      value: repository,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const AdminDashboardScreen(),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('vi');
  });

  testWidgets('chỉ hiện "Thu thêm" khi lịch đang chờ hoặc đã xác nhận',
      (tester) async {
    final store = MockStore();
    for (final appointment in [
      _appointment(
        id: 'a-pending',
        bookingCode: 'SBPEND01',
        status: 'pending',
      ),
      _appointment(
        id: 'a-confirmed',
        bookingCode: 'SBCONF01',
        status: 'confirmed',
      ),
      _appointment(
        id: 'a-completed',
        bookingCode: 'SBDONE01',
        status: 'completed',
      ),
      _appointment(
        id: 'a-cancelled',
        bookingCode: 'SBCANC01',
        status: 'cancelled',
      ),
      _appointment(
        id: 'a-no-show',
        bookingCode: 'SBSHOW01',
        status: 'no_show',
      ),
    ]) {
      store.appointments[appointment.id] = appointment;
    }

    await _pumpAdmin(tester, MockAppointmentRepository(store));

    // Nhóm mặc định: Chờ xác nhận.
    expect(find.text('SBPEND01'), findsOneWidget);
    expect(find.textContaining('Thu thêm 126.000 ₫'), findsOneWidget);

    await tester.tap(find.text('Đã xác nhận').first);
    await tester.pumpAndSettle();
    expect(find.text('SBCONF01'), findsOneWidget);
    expect(find.textContaining('Thu thêm 126.000 ₫'), findsOneWidget);

    await tester.tap(find.text('Hoàn thành').first);
    await tester.pumpAndSettle();
    expect(find.text('SBDONE01'), findsOneWidget);
    expect(find.textContaining('Thu thêm'), findsNothing);
    expect(find.text('CỌC 30%'), findsOneWidget);

    await tester.tap(find.text('Đã hủy & Vắng').first);
    await tester.pumpAndSettle();
    expect(find.text('SBCANC01'), findsOneWidget);
    expect(find.text('SBSHOW01'), findsOneWidget);
    expect(find.textContaining('Thu thêm'), findsNothing);
    expect(find.text('CỌC 30%'), findsNWidgets(2));
  });
}
