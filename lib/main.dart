import 'package:flutter/foundation.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'core/localization/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/appointment_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/salon_repository.dart';
import 'data/repositories/firebase/firebase_appointment_repository.dart';
import 'data/repositories/firebase/firebase_auth_repository.dart';
import 'data/repositories/firebase/firebase_booking_repository.dart';
import 'data/repositories/firebase/firebase_salon_repository.dart';
import 'view_models/auth_viewmodel.dart';
import 'views/admin/admin_dashboard_screen.dart';
import 'views/admin/barbers_management_screen.dart';
import 'views/admin/hairstyles_management_screen.dart';
import 'views/admin/home_images_management_screen.dart';
import 'views/admin/pricing_management_screen.dart';
import 'views/admin/products_management_screen.dart';
import 'views/admin/scan_screen.dart';
import 'views/auth/login_screen.dart';
import 'views/auth/profile_screen.dart';
import 'views/auth/register_screen.dart';
import 'views/auth/splash_screen.dart';
import 'views/booking/booking_screen.dart';
import 'views/booking/my_appointments_screen.dart';
import 'views/booking/payment_qr_screen.dart';
import 'views/public/public_screens.dart';
import 'firebase_options.dart';

const bool _useFirebaseEmulator =
    bool.fromEnvironment('USE_EMULATOR', defaultValue: false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode && _useFirebaseEmulator) {
      await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8081);
    }
  }
  await initializeDateFormatting('vi');
  runApp(MultiProvider(
    providers: [
      Provider<AuthRepository>(create: (_) => FirebaseAuthRepository()),
      ChangeNotifierProvider<SalonRepository>(
          create: (_) => FirebaseSalonRepository()),
      Provider<BookingRepository>(create: (_) => FirebaseBookingRepository()),
      Provider<AppointmentRepository>(
          create: (_) => FirebaseAppointmentRepository()),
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
        title: 'Sigma',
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
        initialRoute: '/splash',
        routes: {
          '/': (_) => const HomeScreen(),
          '/splash': (_) => const SplashScreen(),
          '/main': (routeContext) {
            final args = ModalRoute.of(routeContext)?.settings.arguments;
            final tab = args is int ? args : 0;
            if (tab == 1) return const BookingScreen();
            if (tab == 2) return const MyAppointmentsScreen();
            if (tab == 3) return const ProfileScreen();
            return const HomeScreen();
          },
          '/login': (_) => const LoginScreen(),
          '/register': (_) => const RegisterScreen(),
          '/profile': (_) => const ProfileScreen(),
          '/booking': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            if (auth.user == null) {
              return LoginScreen(
                redirectRoute: '/booking',
                redirectArguments: ModalRoute.of(routeContext)?.settings.arguments,
              );
            }
            return BookingScreen(
              preselectedServiceId:
                  _readStringArgument(routeContext, 'preselectedServiceId'),
            );
          },
          '/appointments': (_) => const MyAppointmentsScreen(),
          '/services': (_) => const ServiceListingScreen(),
          '/pricing': (_) => const PricingScreen(),
          '/products': (_) => const ProductsScreen(),
          '/payment-qr': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            if (auth.user == null) {
              return LoginScreen(
                redirectRoute: '/payment-qr',
                redirectArguments: ModalRoute.of(routeContext)?.settings.arguments,
              );
            }
            final id = _readStringArgument(routeContext, 'appointmentId') ??
                _readStringArgument(routeContext);
            if (id == null || id.isEmpty) return const MyAppointmentsScreen();
            return PaymentQrScreen(appointmentId: id);
          },
          '/admin': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const AdminDashboardScreen()
                : const LoginScreen();
          },
          '/admin/pricing': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const PricingManagementScreen()
                : const LoginScreen();
          },
          '/admin/products': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const ProductsManagementScreen()
                : const LoginScreen();
          },
          '/admin/barbers': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const BarbersManagementScreen()
                : const LoginScreen();
          },
          '/admin/hairstyles': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const HairstylesManagementScreen()
                : const LoginScreen();
          },
          '/admin/home-images': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin
                ? const HomeImagesManagementScreen()
                : const LoginScreen();
          },
          '/admin/scan': (routeContext) {
            final auth = routeContext.read<AuthViewModel>();
            return auth.isAdmin ? const ScanScreen() : const LoginScreen();
          },
        },
      );
}

/// Đọc tham số route dạng `String` trực tiếp hoặc `Map[key]`.
String? _readStringArgument(BuildContext context, [String? key]) {
  final args = ModalRoute.of(context)?.settings.arguments;
  if (args is String) {
    final trimmed = args.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  if (args is Map) {
    final value = key == null ? args['appointmentId'] : args[key];
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
  return null;
}
