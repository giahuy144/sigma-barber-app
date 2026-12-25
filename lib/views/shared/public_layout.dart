import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_tokens.dart';
import '../../view_models/auth_viewmodel.dart';
import 'local_asset_image.dart';

class PublicLayout extends StatelessWidget {
  const PublicLayout({
    super.key,
    required this.child,
    this.currentRoute = '/',
    this.showFooter = true,
  });

  final Widget child;
  final String currentRoute;
  final bool showFooter;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvas,
        body: Column(
          children: [
            _SiteHeader(currentRoute: currentRoute),
            Container(
              width: double.infinity,
              color: AppColors.soft,
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Center(
                child: Text(
                  AppStrings.of(context).t('sampleDataNotice'),
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ),
            ),
            Expanded(
              child: child,
            ),
            if (showFooter) const _SiteFooter(),
          ],
        ),
      );
}

class _SiteHeader extends StatelessWidget {
  const _SiteHeader({required this.currentRoute});
  final String currentRoute;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final user = context.watch<AuthViewModel>().user;
    final wide = MediaQuery.sizeOf(context).width >=
        AppTokens.desktopNavigationBreakpoint;
    final links = <(String, String)>[
      (strings.t('navHome'), '/'),
      (strings.t('navServices'), '/services'),
      (strings.t('navPricing'), '/pricing'),
      (strings.t('navAppointments'), '/appointments'),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppTokens.contentMaxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.pageGutter,
              vertical: 14,
            ),
            child: Row(
              children: [
                const BrandLogo(),
                const Spacer(),
                if (wide)
                  ...links.map((entry) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: _NavLink(
                          label: entry.$1,
                          route: entry.$2,
                          selected: currentRoute == entry.$2,
                        ),
                      )),
                if (!wide)
                  PopupMenuButton<String>(
                    tooltip: strings.t('navServices'),
                    icon: const Icon(Icons.menu_rounded),
                    onSelected: (route) =>
                        Navigator.of(context).pushNamed(route),
                    itemBuilder: (context) => links
                        .map((entry) => PopupMenuItem<String>(
                              value: entry.$2,
                              child: Text(entry.$1),
                            ))
                        .toList(),
                  ),
                const SizedBox(width: 12),
                if (wide && user == null)
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pushNamed('/login'),
                    child: Text(strings.t('navLogin')),
                  )
                else
                  IconButton(
                    tooltip: strings.t('navAccount'),
                    onPressed: () => Navigator.of(context)
                        .pushNamed(user == null ? '/login' : '/profile'),
                    icon: const Icon(Icons.person_outline_rounded),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink(
      {required this.label, required this.route, this.selected = false});
  final String label;
  final String route;
  final bool selected;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => Navigator.of(context).pushNamed(route),
        style: TextButton.styleFrom(
          foregroundColor: selected ? AppColors.brand : AppColors.ink,
        ),
        child: Text(label),
      );
}

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(Icons.content_cut_rounded,
              color: Colors.white, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.t('brand'),
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, height: 1)),
            if (!compact)
              Text(strings.t('brandTagline'),
                  style: const TextStyle(
                      color: AppColors.brand,
                      fontSize: 8,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w700)),
          ],
        ),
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
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          Text(title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  )),
          if (body != null) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Text(body!,
                  style: const TextStyle(color: AppColors.muted, fontSize: 15)),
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
      this.icon = Icons.arrow_forward_rounded,
      this.expand = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton.icon(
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
          color: AppColors.brand,
          fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
          fontSize: emphasized ? 18 : 14,
        ));
  }
}

class ServiceTile extends StatefulWidget {
  const ServiceTile(
      {super.key,
      required this.name,
      required this.minutes,
      required this.price,
      this.imagePath,
      this.onTap,
      this.trailing});
  final String name;
  final int minutes;
  final int price;
  final String? imagePath;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  State<ServiceTile> createState() => _ServiceTileState();
}

class _ServiceTileState extends State<ServiceTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(AppTokens.cardRadius),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.soft : AppColors.canvas,
              borderRadius: BorderRadius.circular(AppTokens.cardRadius),
              border: Border.all(
                  color: _hovered ? AppColors.brand : AppColors.line),
            ),
            child: Row(
              children: [
                if (widget.imagePath != null)
                  LocalAssetImage(
                    imagePath: widget.imagePath,
                    width: 64,
                    height: 64,
                    fallbackIcon: Icons.content_cut_rounded,
                    borderRadius: BorderRadius.circular(10),
                  )
                else
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.content_cut_rounded,
                        color: AppColors.brand),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.name,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 5),
                      Text(
                          AppStrings.of(context).t(
                              'durationMinutes', {'minutes': widget.minutes}),
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 13)),
                    ],
                  ),
                ),
                MoneyText(widget.price),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 12),
                  widget.trailing!,
                ],
              ],
            ),
          ),
        ),
      );
}

class _SiteFooter extends StatelessWidget {
  const _SiteFooter();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final wide = MediaQuery.sizeOf(context).width >= AppTokens.mobileBreakpoint;
    return Container(
      width: double.infinity,
      color: AppColors.soft,
      child: SiteContent(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandLogo(),
                  const SizedBox(width: 44),
                  Expanded(child: Text(strings.t('footerAbout'))),
                  Expanded(child: Text(strings.t('address'))),
                  Expanded(child: Text(strings.t('openHours'))),
                  Text(strings.t('copyright'),
                      style: const TextStyle(color: AppColors.muted)),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandLogo(),
                  const SizedBox(height: 12),
                  Text(strings.t('footerAbout')),
                  const SizedBox(height: 4),
                  Text(strings.t('address')),
                  const SizedBox(height: 4),
                  Text(strings.t('openHours')),
                ],
              ),
      ),
    );
  }
}
