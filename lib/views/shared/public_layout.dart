import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_tokens.dart';
import '../../data/models/shop_info_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';

/// Khung trang công khai theo Figma `sigma-barber`: header trắng, thanh điều
/// hướng, nội dung cuộn và footer 3 cột.
class PublicLayout extends StatelessWidget {
  const PublicLayout({
    super.key,
    required this.child,
    this.currentRoute = '/',
    this.showFooter = true,
    this.admin = false,
  });

  final Widget child;
  final String currentRoute;
  final bool showFooter;

  /// Khi bật, header đổi sang nhận diện quản trị và menu quản trị.
  final bool admin;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvas,
        body: Column(
          children: [
            _SiteHeader(currentRoute: currentRoute, admin: admin),
            if (!admin &&
                (currentRoute == '/booking' ||
                    currentRoute == '/appointments'))
              _BookingSubTabBar(currentRoute: currentRoute),
            Expanded(child: child),
            if (showFooter) const _SiteFooter(),
          ],
        ),
      );
}

/// Các mục điều hướng dùng chung cho header khách và quản trị.
List<(String, String)> publicNavItems(AppStrings strings,
        {bool admin = false,
        bool isAdminUser = false,
        bool isLoggedIn = false}) =>
    admin
        ? [
            (strings.t('adminNavAppointments'), '/admin'),
            (strings.t('adminNavServices'), '/admin/pricing'),
            (strings.t('adminNavProducts'), '/admin/products'),
            ('Thợ cắt tóc', '/admin/barbers'),
            (strings.t('navHome'), '/'),
          ]
        : [
            (strings.t('navHome'), '/'),
            (strings.t('navServices'), '/services'),
            (strings.t('navPricing'), '/pricing'),
            (strings.t('navProducts'), '/products'),
            (strings.t('bookingTitle'), '/booking'),
            (strings.t('navAppointments'), '/appointments'),
            if (isLoggedIn) ('Cá nhân', '/profile'),
            if (isAdminUser) (strings.t('adminNavAppointments'), '/admin'),
          ];

class _BookingSubTabBar extends StatelessWidget {
  const _BookingSubTabBar({required this.currentRoute});
  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    final isBooking = currentRoute == '/booking';
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SiteContent(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SubTabButton(
              label: 'Đặt lịch',
              selected: isBooking,
              onTap: isBooking
                  ? null
                  : () => Navigator.of(context)
                      .pushReplacementNamed('/booking'),
            ),
            const SizedBox(width: 24),
            _SubTabButton(
              label: 'Lịch hẹn',
              selected: !isBooking,
              onTap: !isBooking
                  ? null
                  : () => Navigator.of(context)
                      .pushReplacementNamed('/appointments'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubTabButton extends StatelessWidget {
  const _SubTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? AppColors.brand : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.brand : AppColors.muted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
      );
}

class _SiteHeader extends StatelessWidget {
  const _SiteHeader({required this.currentRoute, this.admin = false});
  final String currentRoute;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = context.watch<AuthViewModel>();
    final wide = MediaQuery.sizeOf(context).width >=
        AppTokens.desktopNavigationBreakpoint;
    final links = publicNavItems(
      strings,
      admin: admin,
      isAdminUser: auth.isAdmin,
      isLoggedIn: auth.user != null,
    );
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SiteContent(
        padding: EdgeInsets.fromLTRB(
          AppTokens.pageGutter,
          wide ? 14 : 10,
          AppTokens.pageGutter,
          wide ? 14 : 8,
        ),
        child: Column(
          children: [
            Row(
              children: [
                if (wide) ...[
                  InkWell(
                    onTap: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil('/', (_) => false),
                    borderRadius: BorderRadius.circular(6),
                    child: BrandLogo(admin: admin),
                  ),
                  const SizedBox(width: 40),
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      children: links
                          .map((entry) => _NavLink(
                                label: entry.$1,
                                route: entry.$2,
                                selected: currentRoute == entry.$2,
                              ))
                          .toList(),
                    ),
                  ),
                  _AccountActions(auth: auth, wide: true, admin: admin),
                ] else ...[
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          onTap: () => Navigator.of(context)
                              .pushNamedAndRemoveUntil('/', (_) => false),
                          borderRadius: BorderRadius.circular(6),
                          child: BrandLogo(admin: admin, compact: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: _AccountActions(
                          auth: auth, wide: false, admin: admin),
                    ),
                  ),
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.menu_rounded, color: AppColors.ink),
                    tooltip: 'Menu',
                    onSelected: (route) {
                      if (route == currentRoute) return;
                      if (route == '/') {
                        Navigator.of(context)
                            .pushNamedAndRemoveUntil('/', (_) => false);
                      } else {
                        Navigator.of(context).pushNamed(route);
                      }
                    },
                    itemBuilder: (_) => links
                        .map((entry) => PopupMenuItem<String>(
                              value: entry.$2,
                              child: Text(
                                entry.$1,
                                style: TextStyle(
                                  fontWeight: currentRoute == entry.$2
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: currentRoute == entry.$2
                                      ? AppColors.brand
                                      : AppColors.ink,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountActions extends StatelessWidget {
  const _AccountActions(
      {required this.auth, required this.wide, this.admin = false});
  final AuthViewModel auth;
  final bool wide;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final user = auth.user;
    final isAdmin = auth.isAdmin;
    if (admin) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (wide)
            TextButton(
              onPressed: () => Navigator.of(context)
                  .pushNamedAndRemoveUntil('/', (_) => false),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(strings.t('navHome')),
            ),
          TextButton.icon(
            onPressed: () async {
              await auth.signOut();
              if (context.mounted) {
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/login', (_) => false);
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(strings.t('logout')),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (user == null)
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed('/login'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Text(strings.t('navLogin')),
          )
        else ...[
          if (wide)
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed(
                  isAdmin ? '/admin' : '/profile'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(isAdmin ? strings.t('adminNavAppointments') : user.fullName),
            )
          else
            IconButton(
              tooltip: strings.t('navAccount'),
              onPressed: () => Navigator.of(context).pushNamed(
                  isAdmin ? '/admin' : '/profile'),
              icon: const Icon(Icons.person_outline_rounded),
            ),
          if (isAdmin && !wide)
            IconButton(
              tooltip: strings.t('adminViewPricing'),
              onPressed: () => Navigator.of(context).pushNamed('/admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
        ],
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () => Navigator.of(context).pushNamed('/booking'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          child: Text(strings.t('bookNow')),
        ),
      ],
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.label,
    required this.route,
    this.selected = false,
    this.compact = false,
  });
  final String label;
  final String route;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () {
          if (selected) return;
          Navigator.of(context).pushNamed(route);
        },
        style: TextButton.styleFrom(
          foregroundColor: selected ? AppColors.brand : AppColors.ink,
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 8),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: TextStyle(
            fontSize: compact ? 12.5 : 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        child: Text(label),
      );
}

/// Wordmark "Sigma." theo tinh thần logo chữ serif của Figma.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.compact = false, this.admin = false});
  final bool compact;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '${strings.t('brand')}.',
          style: const TextStyle(
            fontFamily: AppTokens.displayFontFamily,
            fontSize: 30,
            height: 1,
            color: AppColors.brand,
            letterSpacing: -0.4,
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 8),
          Text(
            strings.t(admin ? 'adminEyebrow' : 'brandTagline'),
            style: const TextStyle(
              color: AppColors.brand,
              fontSize: 8.5,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ],
    );
  }
}

class SiteContent extends StatelessWidget {
  const SiteContent({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppTokens.contentMaxWidth),
          child: Padding(
            padding: padding ??
                const EdgeInsets.symmetric(
                    horizontal: AppTokens.pageGutter, vertical: 32),
            child: child,
          ),
        ),
      );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(
      {super.key, required this.title, this.eyebrow, this.body});
  final String title;
  final String? eyebrow;
  final String? body;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow != null) ...[
            Text(eyebrow!,
                style: const TextStyle(
                    color: AppColors.brand,
                    fontSize: 10.5,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
          ],
          Text(title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 30,
                    height: 1.2,
                    letterSpacing: -0.5,
                  )),
          if (body != null) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Text(body!,
                  style: const TextStyle(
                      color: AppColors.muted, fontSize: 14, height: 1.5)),
            ),
          ],
        ],
      );
}

class PrimaryAction extends StatelessWidget {
  const PrimaryAction(
      {super.key,
      required this.label,
      required this.onPressed,
      this.icon,
      this.expand = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = icon == null
        ? ElevatedButton(onPressed: onPressed, child: Text(label))
        : ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.emphasized = false});
  final int amount;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final value = amount
        .toString()
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.');
    return Text(AppStrings.of(context).t('currencyAmount', {'amount': value}),
        style: TextStyle(
          color: emphasized ? AppColors.brand : AppColors.ink,
          fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
          fontSize: emphasized ? 18 : 14,
        ));
  }
}

class _SiteFooter extends StatelessWidget {
  const _SiteFooter();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final shopFuture = context.read<SalonRepository>().getShopInfo();
    final address = FutureBuilder<ShopInfoModel>(
      future: shopFuture,
      builder: (context, snapshot) {
        final info = snapshot.data;
        final addr = (info?.address.trim().isNotEmpty ?? false)
            ? info!.address.trim()
            : strings.t('address');
        final phone = (info?.hotline.trim().isNotEmpty ?? false)
            ? info!.hotline.trim()
            : 'Đang cập nhật';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Địa chỉ: $addr',
                style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text('Hotline: $phone',
                style: const TextStyle(
                    color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            Text(strings.t('openHours'),
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ],
        );
      },
    );
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SiteContent(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const BrandLogo(),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 3,
                    child: Text(strings.t('footerAbout'),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12.5)),
                  ),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: address),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 2,
                    child: Text(strings.t('copyright'),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12)),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandLogo(),
                  const SizedBox(height: 10),
                  Text(strings.t('footerAbout'),
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  address,
                  const SizedBox(height: 10),
                  Text(strings.t('copyright'),
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12)),
                ],
              ),
      ),
    );
  }
}
