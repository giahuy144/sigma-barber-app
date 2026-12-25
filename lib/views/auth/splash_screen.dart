// TODO (TV1): Kiểm tra đăng nhập & phân luồng theo collection admins/<uid>.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../view_models/auth_viewmodel.dart';
import '../home/main_navigation.dart';
import 'login_screen.dart';

/// Màn hình đích theo phiên đăng nhập và vai trò.
Widget homeFor(AuthViewModel auth) {
  if (auth.user == null) return const LoginScreen();
  if (auth.isAdmin) {
    // TODO: thay bằng AdminDashboardScreen của TV4
    return Scaffold(
      appBar: AppBar(title: const Text('Trang Admin')),
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              await auth.signOut();
              if (!context.mounted) return;
              Navigator.pushReplacement(context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
            child: const Text('Đăng xuất'),
          ),
        ),
      ),
    );
  }
  return const MainNavigation();
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final auth = context.read<AuthViewModel>();
    await Future.wait(
        [auth.loadSession(), Future.delayed(const Duration(seconds: 1))]);
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => homeFor(auth)));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.content_cut, size: 80, color: AppColors.brand),
              SizedBox(height: 16),
              Text('BARBER SHOP',
                  style: TextStyle(fontSize: 24, color: AppColors.brand)),
              SizedBox(height: 32),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
}
