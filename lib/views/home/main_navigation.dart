// TODO (TV1): BottomNav (Trang chủ | Đặt lịch | Lịch hẹn | Cá nhân).
import 'package:flutter/material.dart';
import '../auth/profile_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _index = 0;

  // TODO: thay 3 màn tạm bằng HomeScreen, BookingScreen, MyAppointmentsScreen
  static const _pages = <Widget>[
    _Placeholder('Trang chủ'),
    _Placeholder('Đặt lịch'),
    _Placeholder('Lịch hẹn'),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _index, children: _pages),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _index,
          type: BottomNavigationBarType.fixed,
          onTap: (i) => setState(() => _index = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Trang chủ'),
            BottomNavigationBarItem(
                icon: Icon(Icons.content_cut), label: 'Đặt lịch'),
            BottomNavigationBarItem(icon: Icon(Icons.event), label: 'Lịch hẹn'),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Cá nhân'),
          ],
        ),
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title (đang làm)')));
}
