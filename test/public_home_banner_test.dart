import 'package:barber_shop_booking/data/repositories/appointment_repository.dart';
import 'package:barber_shop_booking/data/repositories/auth_repository.dart';
import 'package:barber_shop_booking/data/repositories/booking_repository.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/data/repositories/salon_repository.dart';
import 'package:barber_shop_booking/main.dart';
import 'package:barber_shop_booking/view_models/auth_viewmodel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('vi');
  });

  setUp(() {
    rootBundle.clear();
  });

  testWidgets('public home hero auto-rotates through home images',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MockStore();
    final salon = MockSalonRepository();
    await tester.runAsync(() => salon.saveHomeImages([
          'assets/images/home-hero.avif',
          'assets/images/barbershop-cut.jpg',
        ]));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>(create: (_) => MockAuthRepository()),
          ChangeNotifierProvider<SalonRepository>.value(value: salon),
          Provider<BookingRepository>(
              create: (_) => MockBookingRepository(store)),
          Provider<AppointmentRepository>(
              create: (_) => MockAppointmentRepository(store)),
          ChangeNotifierProvider(
            create: (context) => AuthViewModel(context.read<AuthRepository>()),
          ),
        ],
        child: const BarberApp(),
      ),
    );
    await tester.pump();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final navigator =
        tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.pushReplacementNamed('/main');
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsOneWidget);
    final pageView = tester.widget<PageView>(find.byType(PageView));
    final controller = pageView.controller!;
    expect(controller.page, closeTo(2000, 0.01));

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 700));
    expect(controller.page, closeTo(2001, 0.01));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
