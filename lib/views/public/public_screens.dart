import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_tokens.dart';
import '../../data/models/barber_model.dart';
import '../../data/models/hairstyle_model.dart';
import '../../data/models/shop_info_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../shared/public_layout.dart';
import '../shared/local_asset_image.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final salon = context.read<SalonRepository>();
    final shopInfo = salon.getShopInfo();
    return PublicLayout(
      currentRoute: '/',
      child: ListView(
        children: [
          SiteContent(
            padding: const EdgeInsets.fromLTRB(24, 44, 24, 28),
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= AppTokens.mobileBreakpoint;
              final hero = _HeroPanel(
                title: strings.t('heroTitle'),
                body: strings.t('heroBody'),
                onBook: () => Navigator.of(context).pushNamed('/booking'),
              );
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    hero,
                    const SizedBox(height: 18),
                    _HeroPhoto(shopInfo: shopInfo, height: 320),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: hero),
                  const SizedBox(width: 28),
                  Expanded(child: _HeroPhoto(shopInfo: shopInfo, height: 420)),
                ],
              );
            }),
          ),
          SiteContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(
                  eyebrow: strings.t('servicesEyebrow'),
                  title: strings.t('servicesTitle'),
                  body: strings.t('servicesBody'),
                ),
                const SizedBox(height: 24),
                FutureBuilder<List<ServiceModel>>(
                  future: salon.getServices(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const _LoadingGrid();
                    }
                    if (snapshot.hasError) {
                      return _InlineError(
                          onRetry: () => (context as Element).markNeedsBuild());
                    }
                    final services = snapshot.data ?? [];
                    if (services.isEmpty) return const _EmptyNotice();
                    return _ResponsiveGrid(
                      minCardWidth: 270,
                      children: services
                          .take(4)
                          .map((service) => ServiceTile(
                                name: service.name,
                                minutes: service.durationMinutes,
                                price: service.price,
                                imagePath: service.imageUrl,
                                onTap: () =>
                                    Navigator.of(context).pushNamed('/pricing'),
                              ))
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed('/services'),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(strings.t('viewAll')),
                ),
              ],
            ),
          ),
          Container(
            color: AppColors.soft,
            child: SiteContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    eyebrow: strings.t('stylesEyebrow'),
                    title: strings.t('stylesTitle'),
                    body: strings.t('stylesBody'),
                  ),
                  const SizedBox(height: 24),
                  FutureBuilder<List<HairstyleModel>>(
                    future: salon.getHairstyles(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const _LoadingGrid();
                      }
                      if (snapshot.hasError) return const _EmptyNotice();
                      final styles = snapshot.data ?? [];
                      return _ResponsiveGrid(
                        minCardWidth: 330,
                        children: styles
                            .map((style) => _StyleCard(style: style))
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          SiteContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(title: strings.t('teamTitle')),
                const SizedBox(height: 24),
                FutureBuilder<List<BarberModel>>(
                  future: salon.getBarbers(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const _LoadingGrid();
                    }
                    if (snapshot.hasError) return const _EmptyNotice();
                    return _ResponsiveGrid(
                      minCardWidth: 220,
                      children: (snapshot.data ?? [])
                          .map((barber) => _BarberCard(barber: barber))
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 40),
                Center(
                  child: FilledButton.tonalIcon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/booking'),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(strings.t('bookNow')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceListingScreen extends StatefulWidget {
  const ServiceListingScreen({super.key});
  @override
  State<ServiceListingScreen> createState() => _ServiceListingScreenState();
}

class _ServiceListingScreenState extends State<ServiceListingScreen> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final salon = context.read<SalonRepository>();
    return PublicLayout(
      currentRoute: '/services',
      child: FutureBuilder<List<ServiceModel>>(
        future: salon.getServices(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(strings.t('errorGeneric')));
          }
          final allServices = snapshot.data ?? [];
          final categories = [
            strings.t('all'),
            ...allServices.map((item) => item.category).toSet()
          ];
          final services = allServices
              .where((service) =>
                  _category == null || service.category == _category)
              .toList();
          return ListView(
            children: [
              SiteContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeading(
                      eyebrow: strings.t('serviceEyebrow'),
                      title: strings.t('priceTitle'),
                      body: strings.t('priceBody'),
                    ),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: categories
                          .map((category) => ChoiceChip(
                                label: Text(category),
                                selected: category == strings.t('all')
                                    ? _category == null
                                    : _category == category,
                                onSelected: (_) => setState(() => _category =
                                    category == strings.t('all')
                                        ? null
                                        : category),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 24),
                    if (services.isEmpty)
                      _EmptySearch(strings: strings)
                    else
                      _ResponsiveGrid(
                        minCardWidth: 320,
                        children: services
                            .map((service) => ServiceTile(
                                  name: service.name,
                                  minutes: service.durationMinutes,
                                  price: service.price,
                                  imagePath: service.imageUrl,
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/booking'),
                                ))
                            .toList(),
                      ),
                    const SizedBox(height: 20),
                    Text(strings.t('priceNote'),
                        style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key});
  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  String _query = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      currentRoute: '/pricing',
      child: FutureBuilder<List<ServiceModel>>(
        future: context.read<SalonRepository>().getServices(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError)
            return Center(child: Text(strings.t('errorGeneric')));
          final allServices = snapshot.data ?? [];
          final categories = [
            strings.t('all'),
            ...allServices.map((item) => item.category).toSet()
          ];
          final services = allServices
              .where((service) =>
                  service.name
                      .toLowerCase()
                      .contains(_query.trim().toLowerCase()) &&
                  (_category == null || service.category == _category))
              .toList();
          return ListView(
            children: [
              SiteContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeading(
                      eyebrow: strings.t('serviceEyebrow'),
                      title: strings.t('priceTitle'),
                      body: strings.t('priceBody'),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: strings.t('searchService'),
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      children: categories
                          .map((category) => ChoiceChip(
                                label: Text(category),
                                selected: category == strings.t('all')
                                    ? _category == null
                                    : _category == category,
                                onSelected: (_) => setState(() => _category =
                                    category == strings.t('all')
                                        ? null
                                        : category),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 24),
                    if (services.isEmpty)
                      _EmptySearch(strings: strings)
                    else
                      _ResponsiveGrid(
                        minCardWidth: 320,
                        children: services
                            .map((service) => ServiceTile(
                                  name: service.name,
                                  minutes: service.durationMinutes,
                                  price: service.price,
                                  imagePath: service.imageUrl,
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/booking'),
                                ))
                            .toList(),
                      ),
                    const SizedBox(height: 24),
                    Text(strings.t('priceNote'),
                        style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.shopInfo, required this.height});
  final Future<ShopInfoModel> shopInfo;
  final double height;

  @override
  Widget build(BuildContext context) => FutureBuilder<ShopInfoModel>(
        future: shopInfo,
        builder: (context, snapshot) => LocalAssetImage(
          imagePath: snapshot.data?.heroImageUrl,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          fallbackIcon: Icons.storefront_outlined,
          borderRadius: BorderRadius.circular(16),
        ),
      );
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel(
      {required this.title, required this.body, required this.onBook});
  final String title;
  final String body;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.sand,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppStrings.of(context).t('brandEyebrow'),
                style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    fontSize: 11)),
            const SizedBox(height: 18),
            Text(title,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                      letterSpacing: -1,
                    )),
            const SizedBox(height: 16),
            Text(body,
                style: const TextStyle(color: AppColors.muted, fontSize: 16)),
            const SizedBox(height: 24),
            PrimaryAction(
                label: AppStrings.of(context).t('bookNow'), onPressed: onBook),
          ],
        ),
      );
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.style});
  final HairstyleModel style;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalAssetImage(
              imagePath: style.imageUrl,
              height: 190,
              width: double.infinity,
              fallbackIcon: Icons.content_cut_rounded,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(style.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(style.description,
                        style: const TextStyle(color: AppColors.muted)),
                  ]),
            ),
          ],
        ),
      );
}

class _BarberCard extends StatelessWidget {
  const _BarberCard({required this.barber});
  final BarberModel barber;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          LocalAssetImage(
            imagePath: barber.avatarUrl,
            width: 56,
            height: 56,
            fallbackIcon: Icons.person_outline_rounded,
            borderRadius: BorderRadius.circular(28),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(barber.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(barber.specialty,
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12)),
              ])),
        ]),
      );
}

class _ResponsiveGrid extends StatelessWidget {
  const _ResponsiveGrid({required this.children, required this.minCardWidth});
  final List<Widget> children;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final count = (constraints.maxWidth / minCardWidth).floor().clamp(1, 4);
        return GridView.count(
          crossAxisCount: count,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: count == 1 ? 2.65 : 2.35,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: children,
        );
      });
}

class _LoadingGrid extends StatelessWidget {
  const _LoadingGrid();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: CircularProgressIndicator(),
        ),
      );
}

class _EmptyNotice extends StatelessWidget {
  const _EmptyNotice();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Icon(Icons.content_cut_outlined, color: AppColors.muted),
        ),
      );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(AppStrings.of(context).t('errorGeneric'))),
        TextButton(
            onPressed: onRetry, child: Text(AppStrings.of(context).t('retry'))),
      ]);
}

class _EmptySearch extends StatelessWidget {
  const _EmptySearch({required this.strings});
  final AppStrings strings;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Column(children: [
            const Icon(Icons.search_off_rounded,
                size: 36, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(strings.t('searchEmptyTitle'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(strings.t('searchEmptyBody'),
                style: const TextStyle(color: AppColors.muted)),
          ]),
        ),
      );
}
