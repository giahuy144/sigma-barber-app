import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/localization/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/appointment_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/mock/mock_repositories.dart';
import 'data/repositories/salon_repository.dart';
import 'view_models/auth_viewmodel.dart';
import 'views/admin/pricing_management_screen.dart';
import 'views/auth/login_screen.dart';
import 'views/auth/profile_screen.dart';
import 'views/auth/register_screen.dart';
import 'views/booking/booking_screen.dart';
import 'views/booking/my_appointments_screen.dart';
import 'views/public/public_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('vi');
  final store = MockStore();
  runApp(MultiProvider(
    providers: [
      Provider<AuthRepository>(create: (_) => MockAuthRepository()),
      Provider<SalonRepository>(create: (_) => MockSalonRepository()),
      Provider<BookingRepository>(create: (_) => MockBookingRepository(store)),
      Provider<AppointmentRepository>(
          create: (_) => MockAppointmentRepository(store)),
      ChangeNotifierProvider(
          create: (context) => AuthViewModel(context.read<AuthRepository>())),
    ],
    child: const BarberApp(),
  ));
}

class BarberApp extends StatelessWidget {
  const BarberApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'nếp. · Tiệm tóc nam',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          AppStrings.delegate,
        ],
        initialRoute: '/',
        routes: {
          '/': (_) => const HomeScreen(),
          '/services': (_) => const ServiceListingScreen(),
          '/pricing': (_) => const PricingScreen(),
          '/booking': (_) => const BookingScreen(),
          '/appointments': (_) => const MyAppointmentsScreen(),
          '/login': (_) => const LoginScreen(),
          '/register': (_) => const RegisterScreen(),
          '/profile': (_) => const ProfileScreen(),
          '/admin/pricing': (routeContext) =>
              routeContext.read<AuthViewModel>().isAdmin
                  ? const PricingManagementScreen()
                  : const LoginScreen(),
        },
      );
}
