import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../auth/profile_screen.dart';
import '../booking/booking_screen.dart';
import '../booking/my_appointments_screen.dart';
import '../chat/chat_screen.dart';
import 'home_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _index = 0;

  void _book([String? serviceId]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingScreen(preselectedServiceId: serviceId),
      ),
    );
  }

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ChatSupportScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    final pages = <Widget>[
      HomeScreen(onBook: _book),
      const BookingScreen(),
      const MyAppointmentsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isDesktop
          ? PreferredSize(
              preferredSize: const Size.fromHeight(76),
              child: _DesktopHeader(
                index: _index,
                onTap: (index) => setState(() => _index = index),
                onBook: () => _book(),
              ),
            )
          : AppBar(
              title: const _Brand(),
              actions: [
                TextButton(
                  onPressed: () => _book(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.goldDark,
                  ),
                  child: const Text('ĐẶT LỊCH'),
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openChat,
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.chat_bubble_outline),
        label: const Text('Chat tư vấn'),
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (index) => setState(() => _index = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Trang chủ',
                ),
                NavigationDestination(
                  icon: Icon(Icons.content_cut_outlined),
                  selectedIcon: Icon(Icons.content_cut),
                  label: 'Đặt lịch',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_outlined),
                  selectedIcon: Icon(Icons.event),
                  label: 'Lịch hẹn',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Cá nhân',
                ),
              ],
            ),
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({
    required this.index,
    required this.onTap,
    required this.onBook,
  });

  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Row(
              children: [
                const _Brand(),
                const Spacer(),
                _DesktopLink(
                  label: 'Trang chủ',
                  selected: index == 0,
                  onTap: () => onTap(0),
                ),
                _DesktopLink(
                  label: 'Đặt lịch',
                  selected: index == 1,
                  onTap: () => onTap(1),
                ),
                _DesktopLink(
                  label: 'Lịch hẹn',
                  selected: index == 2,
                  onTap: () => onTap(2),
                ),
                _DesktopLink(
                  label: 'Cá nhân',
                  selected: index == 3,
                  onTap: () => onTap(3),
                ),
                const SizedBox(width: 18),
                FilledButton(
                  onPressed: onBook,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(150, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  child: const Text('ĐẶT LỊCH'),
                ),
              ],
            ),
          ),
        ),
      );
}

class _DesktopLink extends StatelessWidget {
  const _DesktopLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: selected ? AppColors.goldDark : AppColors.text,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      );
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.ink,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.content_cut,
              color: AppColors.gold,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SIGMA',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
              Text(
                'BARBER',
                style: TextStyle(
                  color: AppColors.goldDark,
                  fontSize: 9,
                  height: 1.2,
                  letterSpacing: 4,
                ),
              ),
            ],
          ),
        ],
      );
}
