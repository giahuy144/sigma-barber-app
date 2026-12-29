import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/hairstyle_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/shop_info_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/home_viewmodel.dart';
import '../shared/local_asset_image.dart';

/// Trang chủ (TV2) — 3 khu vực: Banner + giới thiệu tiệm, kiểu tóc lướt ngang,
/// tìm kiếm & danh sách dọc gói dịch vụ. Không phụ thuộc PublicLayout web.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {
  late final HomeViewModel _viewModel;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _viewModel = HomeViewModel(context.read<SalonRepository>())..loadHomeData();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Quay lại app (hoặc tab trình duyệt) thì làm mới dữ liệu, gồm cả ảnh banner.
    if (state == AppLifecycleState.resumed) {
      _viewModel.loadHomeData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Mở màn Đặt lịch kèm `preselectedServiceId` (truyền qua route arguments).
  void _openBooking({String? serviceId}) {
    final arguments = <String, dynamic>{
      if (serviceId != null) 'preselectedServiceId': serviceId,
    };
    Navigator.of(context).pushNamed('/booking', arguments: arguments);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(color: AppColors.brand),
                ),
              ),
              child: const Icon(
                Icons.content_cut_rounded,
                size: 17,
                color: AppColors.brand,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              strings.t('brand'),
              style: const TextStyle(
                color: AppColors.brand,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'TIỆM TÓC NAM',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 10,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: ChangeNotifierProvider<HomeViewModel>.value(
        value: _viewModel,
        child: Consumer<HomeViewModel>(
          builder: (context, viewModel, _) {
            if (viewModel.isLoading &&
                viewModel.services.isEmpty &&
                viewModel.shopInfo == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (viewModel.errorMessage != null &&
                viewModel.services.isEmpty &&
                viewModel.shopInfo == null) {
              return _ErrorState(
                message: viewModel.errorMessage!,
                onRetry: viewModel.loadHomeData,
              );
            }
            return RefreshIndicator(
              color: AppColors.brand,
              backgroundColor: AppColors.surface,
              onRefresh: viewModel.loadHomeData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  // 1. Banner + thẻ giới thiệu tiệm
                  _HeroBanner(
                    shopInfo: viewModel.shopInfo,
                    homeImages: viewModel.homeImages,
                    onBookNow: () => _openBooking(),
                  ),
                  if (viewModel.shopInfo != null)
                    _ShopInfoCard(shopInfo: viewModel.shopInfo!),
                  const SizedBox(height: 24),
                  // 2. Kiểu tóc nam lướt ngang
                  const _SectionHeader(
                    title: 'Kiểu tóc nam',
                    subtitle:
                        'Tham khảo kiểu tóc hợp khuôn mặt, dễ chăm mỗi ngày',
                  ),
                  const SizedBox(height: 12),
                  _HairstyleStrip(hairstyles: viewModel.hairstyles),
                  const SizedBox(height: 24),
                  // 3. Tìm kiếm + danh sách dọc gói dịch vụ
                  const _SectionHeader(
                    title: 'Gói dịch vụ & bảng giá',
                    subtitle: 'Chọn gói phù hợp và đặt lịch ngay',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: TextField(
                      controller: _searchController,
                      onChanged: viewModel.setSearchQuery,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Tìm kiếm dịch vụ...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: viewModel.searchQuery.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Xóa tìm kiếm',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  viewModel.setSearchQuery('');
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (viewModel.filteredServices.isEmpty)
                    const _EmptyServices()
                  else
                    ...viewModel.filteredServices.map(
                      (service) => _ServiceCard(
                        service: service,
                        onBookNow: () => _openBooking(serviceId: service.id),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Khu vực 1: Banner + thẻ giới thiệu tiệm
// ---------------------------------------------------------------------------

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.shopInfo,
    required this.homeImages,
    required this.onBookNow,
  });

  final ShopInfoModel? shopInfo;
  final List<String> homeImages;
  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    final images = homeImages
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
    final name = (shopInfo?.name.trim().isNotEmpty ?? false)
        ? shopInfo!.name.trim()
        : 'Sigma Barber';

    if (images.isEmpty) {
      return _HeroFallback(name: name, onBookNow: onBookNow);
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      height: 230,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        color: AppColors.sand,
      ),
      clipBehavior: Clip.antiAlias,
      child: _HeroCarousel(
        images: images,
        shopName: name,
        onBookNow: onBookNow,
      ),
    );
  }
}

/// Banner ảnh trang chủ tự động chuyển ảnh theo thời gian, hỗ trợ vuốt tay
/// và chấm chỉ báo có thể bấm để chuyển ảnh.
class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({
    required this.images,
    required this.shopName,
    required this.onBookNow,
  });

  final List<String> images;
  final String shopName;
  final VoidCallback onBookNow;

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  static const _autoPlayInterval = Duration(seconds: 4);
  static const _transitionDuration = Duration(milliseconds: 500);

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
  void didUpdateWidget(covariant _HeroCarousel oldWidget) {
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

  int _currentIndex(int count) {
    final page = _controller.hasClients
        ? (_controller.page?.round() ?? _initialPage)
        : _initialPage;
    return page % count;
  }

  void _goToDot(int index) {
    final count = widget.images.length;
    if (count < 2 || !_controller.hasClients) return;
    final current = _controller.page?.round() ?? _initialPage;
    final currentIndex = current % count;
    if (currentIndex == index) return;
    _controller.animateToPage(
      current + (index - currentIndex),
      duration: _transitionDuration,
      curve: Curves.easeInOut,
    );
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
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: count > 1 ? null : 1,
          onPageChanged: (_) {
            if (mounted) setState(() {});
          },
          itemBuilder: (context, index) {
            final image = widget.images[index % count];
            return LocalAssetImage(
              imagePath: image,
              fit: BoxFit.cover,
              fallbackIcon: Icons.storefront_outlined,
            );
          },
        ),
        // Lớp phủ tối giúp chữ luôn đọc được trên mọi ảnh.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.25, 1.0],
              colors: [Color(0x1A000000), Color(0xD9000000)],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SIGMA BARBER',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.shopName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)],
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Gọn gàng, đúng chất bạn — đặt lịch nhanh, giữ chỗ tận nơi.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: widget.onBookNow,
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(AppStrings.of(context).t('bookNow')),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ],
          ),
        ),
        if (count > 1)
          Positioned(
            top: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x66000000),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < count; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _goToDot(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: _currentIndex(count) == i ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _currentIndex(count) == i
                                ? Colors.white
                                : Colors.white54,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroFallback extends StatelessWidget {
  const _HeroFallback({required this.name, required this.onBookNow});

  final String name;
  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      constraints: const BoxConstraints(minHeight: 190),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.sand, AppColors.surface],
        ),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -24,
            child: Icon(
              Icons.content_cut_rounded,
              size: 150,
              color: AppColors.brand.withValues(alpha: 0.10),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 190),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIGMA BARBER',
                    style: TextStyle(
                      color: AppColors.brand.withValues(alpha: 0.9),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Gọn gàng, đúng chất bạn — đặt lịch nhanh, giữ chỗ tận nơi.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: onBookNow,
                    icon: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(AppStrings.of(context).t('bookNow')),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopInfoCard extends StatelessWidget {
  const _ShopInfoCard({required this.shopInfo});

  final ShopInfoModel shopInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(
            icon: Icons.storefront_outlined,
            label: 'Tiệm',
            value: shopInfo.name,
          ),
          const Divider(height: 20),
          _InfoRow(
            icon: Icons.location_on_outlined,
            label: 'Địa chỉ',
            value: shopInfo.address,
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.schedule_outlined,
            label: 'Giờ mở cửa',
            value: '${shopInfo.openTime} – ${shopInfo.closeTime} hằng ngày',
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.phone_outlined,
            label: 'Hotline',
            value: shopInfo.hotline,
            highlight: true,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.brand),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.trim().isEmpty ? 'Đang cập nhật' : value,
                style: TextStyle(
                  color: highlight ? AppColors.brand : AppColors.ink,
                  fontSize: 14,
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Khu vực 2: Kiểu tóc nam lướt ngang
// ---------------------------------------------------------------------------

class _HairstyleStrip extends StatelessWidget {
  const _HairstyleStrip({required this.hairstyles});

  final List<HairstyleModel> hairstyles;

  @override
  Widget build(BuildContext context) {
    if (hairstyles.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          'Chưa có kiểu tóc mẫu.',
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: hairstyles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) =>
            _HairstyleCard(hairstyle: hairstyles[index]),
      ),
    );
  }
}

class _HairstyleCard extends StatelessWidget {
  const _HairstyleCard({required this.hairstyle});

  final HairstyleModel hairstyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 158,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalAssetImage(
            imagePath: hairstyle.imageUrl,
            width: 158,
            height: 128,
            fallbackIcon: Icons.face_retouching_natural_rounded,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hairstyle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hairstyle.tag.isNotEmpty
                      ? hairstyle.tag
                      : hairstyle.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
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

// ---------------------------------------------------------------------------
// Khu vực 3: Dịch vụ
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onBookNow});

  final ServiceModel service;
  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LocalAssetImage(
                imagePath: service.imageUrl,
                width: 68,
                height: 68,
                borderRadius: BorderRadius.circular(12),
                fallbackIcon: Icons.content_cut_rounded,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (service.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        service.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 14,
                              color: AppColors.muted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${service.durationMinutes} phút',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          formatCurrency(service.price),
                          style: const TextStyle(
                            color: AppColors.brand,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: onBookNow,
              icon: const Icon(Icons.calendar_month_rounded, size: 17),
              label: Text(AppStrings.of(context).t('bookNow')),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyServices extends StatelessWidget {
  const _EmptyServices();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 44, color: AppColors.muted),
            SizedBox(height: 10),
            Text(
              'Không tìm thấy dịch vụ phù hợp',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Thử từ khóa khác hoặc xóa tìm kiếm.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 44, color: AppColors.muted),
            const SizedBox(height: 12),
            const Text(
              'Không thể tải dữ liệu trang chủ',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
      ),
    );
  }
}
