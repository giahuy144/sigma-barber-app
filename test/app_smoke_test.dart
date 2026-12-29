import 'package:barber_shop_booking/data/models/appointment_model.dart';
import 'package:barber_shop_booking/data/repositories/appointment_repository.dart';
import 'package:barber_shop_booking/data/repositories/auth_repository.dart';
import 'package:barber_shop_booking/data/repositories/booking_repository.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/data/repositories/salon_repository.dart';
import 'package:barber_shop_booking/main.dart';
import 'package:barber_shop_booking/view_models/auth_viewmodel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

Future<void> pumpApp(WidgetTester tester, {required Size size}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = MockStore();
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider<AuthRepository>(create: (_) => MockAuthRepository()),
      ChangeNotifierProvider<SalonRepository>(
          create: (_) => MockSalonRepository()),
      Provider<BookingRepository>(create: (_) => MockBookingRepository(store)),
      Provider<AppointmentRepository>(
          create: (_) => MockAppointmentRepository(store)),
      ChangeNotifierProvider(
          create: (context) => AuthViewModel(context.read<AuthRepository>())),
    ],
    child: const BarberApp(),
  ));
  await tester.pump();
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

NavigatorState nav(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

BuildContext appContext(WidgetTester tester) =>
    tester.element(find.byType(BarberApp));

Future<void> signIn(WidgetTester tester, String email) async {
  final auth = Provider.of<AuthViewModel>(appContext(tester), listen: false);
  await auth.signIn(email, '123456');
  await tester.pumpAndSettle();
}

const _seedAppointment = AppointmentModel(
  bookingCode: 'SBTEST01',
  userId: 'u1',
  customerName: 'Khách Seed',
  customerPhone: '0901234567',
  barberId: 'barber-nam',
  barberName: 'Hoàng Nam',
  items: [
    {
      'serviceId': 'svc-cut',
      'name': 'Cắt tóc nam',
      'price': 180000,
      'durationMinutes': 45,
    }
  ],
  totalPrice: 180000,
  totalDurationMinutes: 45,
  paidAmount: 180000,
  remainingAmount: 0,
  date: '2026-12-28',
  timeSlot: '09:00',
  endTime: '09:45',
  slotIds: ['x'],
  paymentOption: 'full',
  transferNote: '',
  status: 'pending',
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('vi');
  });

  setUp(() {
    rootBundle.clear();
  });

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets('trang công khai hiển thị không lỗi ở $size', (tester) async {
      await pumpApp(tester, size: size);
      for (final route in ['/services', '/pricing', '/products']) {
        nav(tester).pushNamed(route);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'route $route');
        if (route == '/products') {
          expect(find.textContaining('Sáp vuốt tóc'), findsWidgets);
        } else {
          expect(find.text('Cắt tóc nam'), findsWidgets);
        }
      }
    });

    testWidgets('trang quản trị hiển thị không lỗi ở $size', (tester) async {
      await pumpApp(tester, size: size);
      await signIn(tester, 'admin@test.com');
      for (final route in ['/admin', '/admin/pricing', '/admin/products']) {
        nav(tester).pushNamed(route);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'route $route');
      }
    });
  }

  testWidgets('quản trị thêm/sửa/xoá lịch hẹn', (tester) async {
    await pumpApp(tester, size: const Size(1440, 900));
    await signIn(tester, 'admin@test.com');
    final repo =
        Provider.of<AppointmentRepository>(appContext(tester), listen: false);
    await repo.saveAppointment(_seedAppointment);
    nav(tester).pushNamed('/admin');
    await tester.pumpAndSettle();
    expect(find.text('SBTEST01'), findsOneWidget);

    // Sửa
    await tester.tap(find.text('Sửa').first);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên khách'), 'Khách Đổi');
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Khách Đổi'), findsOneWidget);

    // Xoá
    await tester.tap(find.text('Xoá').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá lịch'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có đơn trong nhóm này'), findsOneWidget);

    // Thêm
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên khách'), 'Khách Mới');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Số điện thoại'), '0987654321');
    await tester.tap(find.textContaining('Cắt tóc nam ·').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm lịch hẹn'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Khách Mới'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quản trị thêm/xoá dịch vụ và khách thấy ngay', (tester) async {
    await pumpApp(tester, size: const Size(1440, 900));
    await signIn(tester, 'admin@test.com');
    nav(tester).pushNamed('/admin/pricing');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm dịch vụ'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên dịch vụ'), 'Dịch vụ Test');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Thời lượng'), '30');
    await tester.enterText(find.widgetWithText(TextFormField, 'Giá'), '99000');
    await tester.tap(find.widgetWithText(FilledButton, 'Áp dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Dịch vụ Test'), findsOneWidget);

    // Khách thấy dịch vụ mới trên trang Dịch vụ.
    nav(tester).pushNamed('/services');
    await tester.pumpAndSettle();
    expect(find.text('Dịch vụ Test'), findsOneWidget);
    nav(tester).pop();
    await tester.pumpAndSettle();

    // Xoá dịch vụ vừa thêm (nằm cuối bảng).
    await tester.tap(find.byTooltip('Xóa').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Dịch vụ Test'), findsNothing);

    nav(tester).pushNamed('/services');
    await tester.pumpAndSettle();
    expect(find.text('Dịch vụ Test'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quản trị thêm/xoá sản phẩm và khách thấy ngay', (tester) async {
    await pumpApp(tester, size: const Size(1440, 900));
    await signIn(tester, 'admin@test.com');
    nav(tester).pushNamed('/admin/products');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm sản phẩm'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên sản phẩm'), 'Sáp Test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Giá'), '150000');
    await tester.tap(find.widgetWithText(FilledButton, 'Áp dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Sáp Test'), findsOneWidget);

    nav(tester).pushNamed('/products');
    await tester.pumpAndSettle();
    expect(find.text('Sáp Test'), findsOneWidget);
    nav(tester).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Xóa').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Sáp Test'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
