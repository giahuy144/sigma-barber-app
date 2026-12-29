import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_tokens.dart';
import '../../data/models/barber_model.dart';
import '../../data/models/hairstyle_model.dart';
import '../../data/models/product_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/shop_info_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Trang chủ công khai theo phong cách Figma `sigma-barber`.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  SalonRepository? _salon;
  late Future<List<ServiceModel>> _services;
  late Future<List<HairstyleModel>> _styles;
  late Future<List<BarberModel>> _barbers;
  late Future<ShopInfoModel> _shopInfo;
  late Future<List<String>> _homeImages;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _load();
    }
  }

  void _load() {
    final salon = _salon!;
    _services = salon.getServices();
    _styles = salon.getHairstyles();
    _barbers = salon.getBarbers();
    _shopInfo = salon.getShopInfo();
    _homeImages = salon.getHomeImages();
  }

  void _reload() {
    if (!mounted) return;
    setState(_load);
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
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
                    _HeroPhoto(
                      shopInfo: _shopInfo,
                      homeImages: _homeImages,
                      height: 320,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: hero),
                  const SizedBox(width: 28),
                  Expanded(
                    child: _HeroPhoto(
                      shopInfo: _shopInfo,
                      homeImages: _homeImages,
                      height: 420,
                    ),
                  ),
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
                  future: _services,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const _LoadingGrid();
                    }
                    if (snapshot.hasError) {
                      return _InlineError(onRetry: _reload);
                    }
                    final services = snapshot.data ?? [];
                    if (services.isEmpty) return const _EmptyNotice();
                    return _ResponsiveGrid(
                      minCardWidth: 260,
                      children: services
                          .take(4)
                          .map((service) => ServiceTile(
                                name: service.name,
                                minutes: service.durationMinutes,
                                price: service.price,
                                imagePath: service.imageUrl,
                                onTap: () => Navigator.of(context)
                                    .pushNamed('/services'),
                              ))
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed('/services'),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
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
                    future: _styles,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const _LoadingGrid();
                      }
                      if (snapshot.hasError) return const _EmptyNotice();
                      final styles = snapshot.data ?? [];
                      if (styles.isEmpty) return const _EmptyNotice();
                      return _ResponsiveGrid(
                        minCardWidth: 300,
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
                  future: _barbers,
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
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/booking'),
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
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

/// Trang Dịch vụ (Figma `Web 1440/390 · Dịch vụ`): lọc theo nhóm và lưới thẻ
/// dịch vụ có ảnh, thời lượng, giá và nút "Chọn".
class ServiceListingScreen extends StatefulWidget {
  const ServiceListingScreen({super.key});
  @override
  State<ServiceListingScreen> createState() => _ServiceListingScreenState();
}

class _ServiceListingScreenState extends State<ServiceListingScreen> {
  SalonRepository? _salon;
  late Future<List<ServiceModel>> _future;
  String? _category;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _future = salon.getServices();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _salon!.getServices());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      currentRoute: '/services',
      child: FutureBuilder<List<ServiceModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _InlineError(onRetry: _reload),
              ),
            );
          }
          final allServices = snapshot.data ?? [];
          final categories = <String>[
            ...allServices.map((item) => item.category).toSet()
          ];
          if (_category != null && !categories.contains(_category)) {
            _category = null;
          }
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
                      eyebrow: strings.t('servicesPageEyebrow'),
                      title: strings.t('servicesPageTitle'),
                      body: strings.t('servicesPageBody'),
                    ),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FilterPill(
                          label: strings.t('all'),
                          selected: _category == null,
                          onTap: () => setState(() => _category = null),
                        ),
                        ...categories.map((category) => _FilterPill(
                              label: category,
                              selected: _category == category,
                              onTap: () => setState(() => _category = category),
                            )),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (services.isEmpty)
                      _EmptySearch(strings: strings)
                    else
                      _ResponsiveGrid(
                        minCardWidth: 240,
                        children: services
                            .map((service) => ServiceTile(
                                  name: service.name,
                                  minutes: service.durationMinutes,
                                  price: service.price,
                                  imagePath: service.imageUrl,
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/booking', arguments: {
                                    'preselectedServiceId': service.id
                                  }),
                                ))
                            .toList(),
                      ),
                    const SizedBox(height: 24),
                    Text(strings.t('priceNote'),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12.5)),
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

/// Trang Bảng giá (Figma `Web 1440/390 · Bảng giá`): tìm kiếm, lọc nhóm và
/// danh sách nhóm theo danh mục với nút "Đặt lịch".
class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key});
  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  SalonRepository? _salon;
  late Future<List<ServiceModel>> _future;
  String _query = '';
  String? _category;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _future = salon.getServices();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _salon!.getServices());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      currentRoute: '/pricing',
      child: FutureBuilder<List<ServiceModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _InlineError(onRetry: _reload),
              ),
            );
          }
          final allServices = snapshot.data ?? [];
          final categories = <String>[
            ...allServices.map((item) => item.category).toSet()
          ];
          if (_category != null && !categories.contains(_category)) {
            _category = null;
          }
          final keyword = _query.trim().toLowerCase();
          final services = allServices
              .where((service) =>
                  (_category == null || service.category == _category) &&
                  (keyword.isEmpty ||
                      service.name.toLowerCase().contains(keyword)))
              .toList();
          final grouped = <String, List<ServiceModel>>{};
          for (final service in services) {
            grouped.putIfAbsent(service.category, () => []).add(service);
          }
          final pills = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _FilterPill(
                label: strings.t('all'),
                selected: _category == null,
                onTap: () => setState(() => _category = null),
              ),
              ...categories.map((category) => _FilterPill(
                    label: category,
                    selected: _category == category,
                    onTap: () => setState(() => _category = category),
                  )),
            ],
          );
          final search = TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: strings.t('searchService'),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
            ),
          );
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
                    LayoutBuilder(builder: (context, constraints) {
                      if (constraints.maxWidth >= 760) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: pills),
                            const SizedBox(width: 24),
                            SizedBox(width: 300, child: search),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [search, const SizedBox(height: 14), pills],
                      );
                    }),
                    const SizedBox(height: 28),
                    if (services.isEmpty)
                      _EmptySearch(strings: strings)
                    else
                      ...grouped.entries.map((entry) => _PriceGroup(
                            category: entry.key,
                            services: entry.value,
                            onBook: (service) => Navigator.of(context)
                                .pushNamed('/booking', arguments: {
                              'preselectedServiceId': service.id
                            }),
                          )),
                    const SizedBox(height: 12),
                    Text(strings.t('priceNote'),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12.5)),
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

/// Trang Sản phẩm — Figma chưa có frame riêng nên dùng cùng bố cục với trang
/// Dịch vụ (tiêu đề, bộ lọc nhóm, lưới thẻ) để đồng nhất trải nghiệm.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  SalonRepository? _salon;
  late Future<List<ProductModel>> _future;
  String? _category;
  String _query = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _future = salon.getProducts();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _salon!.getProducts());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      currentRoute: '/products',
      child: FutureBuilder<List<ProductModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _InlineError(onRetry: _reload),
              ),
            );
          }
          final allProducts = snapshot.data ?? [];
          final categories = <String>[
            ...allProducts.map((item) => item.category).toSet()
          ];
          if (_category != null && !categories.contains(_category)) {
            _category = null;
          }
          final keyword = _query.trim().toLowerCase();
          final products = allProducts
              .where((product) =>
                  (_category == null || product.category == _category) &&
                  (keyword.isEmpty ||
                      product.name.toLowerCase().contains(keyword)))
              .toList();
          return ListView(
            children: [
              SiteContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeading(
                      eyebrow: strings.t('productsEyebrow'),
                      title: strings.t('productsTitle'),
                      body: strings.t('productsBody'),
                    ),
                    const SizedBox(height: 24),
                    LayoutBuilder(builder: (context, constraints) {
                      final pills = Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _FilterPill(
                            label: strings.t('all'),
                            selected: _category == null,
                            onTap: () => setState(() => _category = null),
                          ),
                          ...categories.map((category) => _FilterPill(
                                label: category,
                                selected: _category == category,
                                onTap: () =>
                                    setState(() => _category = category),
                              )),
                        ],
                      );
                      final search = TextField(
                        onChanged: (value) => setState(() => _query = value),
                        decoration: InputDecoration(
                          hintText: strings.t('searchProduct'),
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 20),
                          isDense: true,
                        ),
                      );
                      if (constraints.maxWidth >= 760) {
                        return Row(
                          children: [
                            Expanded(child: pills),
                            const SizedBox(width: 24),
                            SizedBox(width: 300, child: search),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [search, const SizedBox(height: 14), pills],
                      );
                    }),
                    const SizedBox(height: 24),
                    if (allProducts.isEmpty)
                      _EmptyBlock(
                        icon: Icons.inventory_2_outlined,
                        title: strings.t('productsEmptyTitle'),
                        body: strings.t('productsEmptyBody'),
                      )
                    else if (products.isEmpty)
                      _EmptySearch(strings: strings)
                    else
                      _ResponsiveGrid(
                        minCardWidth: 250,
                        children: products
                            .map((product) => _ProductTile(product: product))
                            .toList(),
                      ),
                    const SizedBox(height: 24),
                    Text(strings.t('productsNote'),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12.5)),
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

/// Thẻ dịch vụ dùng chung cho Trang chủ và trang Dịch vụ.
class ServiceTile extends StatelessWidget {
  const ServiceTile({
    super.key,
    required this.name,
    required this.minutes,
    required this.price,
    required this.imagePath,
    required this.onTap,
  });

  final String name;
  final int minutes;
  final int price;
  final String imagePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.cardRadius),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalAssetImage(
            imagePath: imagePath,
            height: 168,
            width: double.infinity,
            fallbackIcon: Icons.content_cut_rounded,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 5),
                    Text(
                      strings.t('durationMinutes', {'minutes': minutes}),
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12.5),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: MoneyText(price, emphasized: true)),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: onTap,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.brand,
                        side: const BorderSide(color: AppColors.brand),
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(strings.t('chooseService')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});
  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTokens.cardRadius),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalAssetImage(
            imagePath: product.imageUrl,
            height: 168,
            width: double.infinity,
            fallbackIcon: Icons.inventory_2_outlined,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.sand,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    product.category,
                    style: const TextStyle(
                      color: AppColors.brandDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  product.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AppColors.muted, fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: MoneyText(product.price, emphasized: true)),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded,
                            size: 15, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(
                          strings.t('productInStock'),
                          style: const TextStyle(
                            color: AppColors.success,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppColors.brand : AppColors.canvas,
              borderRadius: BorderRadius.circular(AppTokens.pillRadius),
              border: Border.all(
                  color: selected ? AppColors.brand : AppColors.line),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.onBrand : AppColors.ink,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
}

class _PriceGroup extends StatelessWidget {
  const _PriceGroup({
    required this.category,
    required this.services,
    required this.onBook,
  });
  final String category;
  final List<ServiceModel> services;
  final ValueChanged<ServiceModel> onBook;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppTokens.cardRadius),
              border: Border.all(color: AppColors.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < services.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _PriceRow(
                    service: services[i],
                    onBook: () => onBook(services[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.service, required this.onBook});
  final ServiceModel service;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final duration =
        strings.t('durationMinutes', {'minutes': service.durationMinutes});
    final bookButton = FilledButton(
      onPressed: onBook,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(strings.t('bookNow')),
    );
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 640;
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            service.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          if (service.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              service.description,
              style: const TextStyle(
                  color: AppColors.muted, fontSize: 13, height: 1.45),
            ),
          ],
        ],
      );
      if (wide) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 16),
              SizedBox(
                width: 110,
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: AppColors.muted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(duration,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 110,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: MoneyText(service.price, emphasized: true),
                ),
              ),
              const SizedBox(width: 16),
              bookButton,
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            info,
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.schedule_rounded,
                    size: 14, color: AppColors.muted),
                const SizedBox(width: 5),
                Text(duration,
                    style: const TextStyle(
                        color: AppColors.muted, fontSize: 12.5)),
                const Spacer(),
                MoneyText(service.price, emphasized: true),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: bookButton),
          ],
        ),
      );
    });
  }
}

class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({
    required this.shopInfo,
    required this.homeImages,
    required this.height,
  });
  final Future<ShopInfoModel> shopInfo;
  final Future<List<String>> homeImages;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: homeImages,
      builder: (context, imagesSnapshot) {
        final images = (imagesSnapshot.data ?? const <String>[])
            .map((path) => path.trim())
            .where((path) => path.isNotEmpty)
            .toList(growable: false);
        if (images.isNotEmpty) {
          return _HeroBannerCarousel(images: images, height: height);
        }
        return FutureBuilder<ShopInfoModel>(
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
      },
    );
  }
}

/// Khung ảnh bìa trang chủ tự động chuyển ảnh, giữ nguyên kích thước và bo góc
/// như ảnh tĩnh ban đầu; hỗ trợ vuốt tay trên màn hình cảm ứng.
class _HeroBannerCarousel extends StatefulWidget {
  const _HeroBannerCarousel({required this.images, required this.height});
  final List<String> images;
  final double height;

  @override
  State<_HeroBannerCarousel> createState() => _HeroBannerCarouselState();
}

class _HeroBannerCarouselState extends State<_HeroBannerCarousel> {
  static const _autoPlayInterval = Duration(seconds: 4);
  static const _transitionDuration = Duration(milliseconds: 600);

  late PageController _controller;
  Timer? _timer;
  int _initialPage = 0;

  @override
  void initState() {
    super.initState();
    _resetController();
    _startAutoPlay();
  }

  @override
  void didUpdateWidget(covariant _HeroBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameImages(oldWidget.images, widget.images)) {
      _timer?.cancel();
      final oldController = _controller;
      _resetController();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldController.dispose();
      });
      _startAutoPlay();
    }
  }

  void _resetController() {
    final count = widget.images.length;
    _initialPage = count > 1 ? count * 1000 : 0;
    _controller = PageController(initialPage: _initialPage);
  }

  void _startAutoPlay() {
    _timer?.cancel();
    if (widget.images.length < 2) return;
    _timer = Timer.periodic(_autoPlayInterval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (position.isScrollingNotifier.value) return;
      final current = _controller.page?.round() ?? _initialPage;
      _controller.animateToPage(
        current + 1,
        duration: _transitionDuration,
        curve: Curves.easeInOut,
      );
    });
  }

  bool _sameImages(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.images.length;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: PageView.builder(
          controller: _controller,
          itemCount: count > 1 ? null : 1,
          itemBuilder: (context, index) {
            final image = widget.images[index % count];
            return LocalAssetImage(
              imagePath: image,
              height: widget.height,
              width: double.infinity,
              fit: BoxFit.cover,
              fallbackIcon: Icons.storefront_outlined,
            );
          },
        ),
      ),
    );
  }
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

/// Lưới thẻ tự giãn theo chiều cao nội dung (không dùng aspect ratio cố định
/// nên không gây tràn nội dung trên màn hẹp).
class _ResponsiveGrid extends StatelessWidget {
  const _ResponsiveGrid({required this.children, required this.minCardWidth});
  final List<Widget> children;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 16.0;
      final width = constraints.maxWidth;
      final columns =
          ((width + gap) / (minCardWidth + gap)).floor().clamp(1, 4);
      final cardWidth = (width - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children
            .map((child) => SizedBox(width: cardWidth, child: child))
            .toList(),
      );
    });
  }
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

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock(
      {required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Column(children: [
            Icon(icon, size: 36, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted)),
          ]),
        ),
      );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Row(children: [
      Expanded(child: Text(strings.t('errorGeneric'))),
      TextButton(onPressed: onRetry, child: Text(strings.t('retry'))),
    ]);
  }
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
