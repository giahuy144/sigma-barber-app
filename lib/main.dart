// TODO (TV1): Khởi tạo Firebase & bọc MultiProvider toàn app.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/repositories/appointment_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/booking_repository.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/mock/mock_repositories.dart';
import 'data/repositories/salon_repository.dart';
import 'view_models/auth_viewmodel.dart';
import 'views/auth/splash_screen.dart';

void main() {
  final store = MockStore();
  runApp(
    MultiProvider(
      providers: [
        // Tuần 2: chỉ đổi các dòng Mock... sang bản Firebase.
        Provider<AuthRepository>(create: (_) => MockAuthRepository()),
        Provider<SalonRepository>(create: (_) => MockSalonRepository()),
        Provider<BookingRepository>(
            create: (_) => MockBookingRepository(store)),
        Provider<ChatRepository>(
          create: (_) => MockChatRepository(store),
        ),
        Provider<AppointmentRepository>(
            create: (_) => MockAppointmentRepository(store)),
        ChangeNotifierProvider(
            create: (c) => AuthViewModel(c.read<AuthRepository>())),
      ],
      child: const BarberApp(),
    ),
  );
}

class BarberApp extends StatelessWidget {
  const BarberApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Sigma Barber',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const SplashScreen(),
      );
}
