import 'package:barber_shop_booking/core/localization/app_strings.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:barber_shop_booking/core/theme/app_theme.dart';
import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:barber_shop_booking/data/repositories/salon_repository.dart';
import 'package:barber_shop_booking/views/home/home_screen.dart';
import 'package:barber_shop_booking/views/shared/local_asset_image.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home banner auto-rotates through home images', (tester) async {
    final repo = MockSalonRepository();
    await tester.runAsync(() => repo.saveHomeImages([
          'assets/images/home-hero.avif',
          'assets/images/barbershop-cut.jpg',
        ]));

    await tester.pumpWidget(
      ChangeNotifierProvider<SalonRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            AppStrings.delegate,
          ],
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsOneWidget);
    final pageView = tester.widget<PageView>(find.byType(PageView));
    final controller = pageView.controller!;
    expect(controller.page, closeTo(2000, 0.01));
    expect(find.byType(LocalAssetImage), findsWidgets);

    // After the 4-second auto-play interval plus transition, page advances by 1.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));
    expect(controller.page, closeTo(2001, 0.01));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
