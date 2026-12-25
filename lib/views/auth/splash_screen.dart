// TODO (TV1): Kiểm tra đăng nhập & phân luồng theo collection admins/<uid>.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../admin/pricing_management_screen.dart';
import '../home/main_navigation.dart';
import 'login_screen.dart';

/// Màn hình đích theo phiên đăng nhập và vai trò.
Widget homeFor(AuthViewModel auth) {
  if (auth.user == null) return const LoginScreen();
  if (auth.isAdmin) return const PricingManagementScreen();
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
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.content_cut, size: 80, color: AppColors.brand),
              const SizedBox(height: 16),
              Text(AppStrings.of(context).t('brand'),
                  style: const TextStyle(fontSize: 24, color: AppColors.brand)),
              const SizedBox(height: 32),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      );
}
