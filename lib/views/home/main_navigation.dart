import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../auth/profile_screen.dart';
import '../booking/booking_screen.dart';
import '../booking/my_appointments_screen.dart';
import 'home_screen.dart';

/// Khung điều hướng chính của khách hàng với 4 tab cố định.
///
/// Có thể mở thẳng một tab bằng [initialIndex]. Để chuyển tab từ bên ngoài,
/// truyền [initialIndex] khi pushNamed('/main', arguments: index) hoặc dùng
/// [MainNavigation.navigateTo] với GlobalKey.
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key, this.initialIndex = 0});

  final int initialIndex;

  static const int homeTab = 0;
  static const int bookingTab = 1;
  static const int appointmentsTab = 2;
  static const int profileTab = 3;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    BookingScreen(),
    MyAppointmentsScreen(),
    ProfileScreen(),
  ];

  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _pages.length - 1);
  }

  void _onTap(int index, AuthViewModel auth) {
    final strings = AppStrings.of(context);
    // Khách vẫn xem được trang chủ, nhưng đặt lịch bắt buộc đăng nhập.
    if (index == MainNavigation.bookingTab && auth.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.t('loginBody'))),
      );
      Navigator.of(context).pushNamed('/login');
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = context.watch<AuthViewModel>();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: BottomNavigationBar(
          currentIndex: _index,
          onTap: (index) => _onTap(index, auth),
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined),
              activeIcon: const Icon(Icons.home_rounded),
              label: strings.t('navHome'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.calendar_month_outlined),
              activeIcon: const Icon(Icons.calendar_month_rounded),
              label: strings.t('bookingTitle'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.event_note_outlined),
              activeIcon: const Icon(Icons.event_note_rounded),
              label: strings.t('navAppointments'),
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Cá nhân',
            ),
          ],
        ),
      ),
    );
  }
}
