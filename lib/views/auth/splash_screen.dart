import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';

/// Màn hình khởi động: kiểm tra phiên đăng nhập & phân luồng theo vai trò.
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
    await Future.wait([
      auth.loadSession(),
      Future<void>.delayed(const Duration(seconds: 1)),
    ]);
    if (!mounted) return;
    // Chưa đăng nhập -> Login (có lối vào xem với tư cách khách).
    // Admin -> Admin Dashboard. Khách -> MainNavigation.
    Navigator.of(context).pushReplacementNamed(_routeFor(auth));
  }

  String _routeFor(AuthViewModel auth) {
    if (auth.user == null) return '/login';
    if (auth.isAdmin) return '/admin';
    return '/main';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.brand, width: 2),
              ),
              child: const Icon(
                Icons.content_cut_rounded,
                size: 44,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              strings.t('brand'),
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: AppColors.brand,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.t('brandTagline'),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 36),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
