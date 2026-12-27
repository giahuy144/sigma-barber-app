import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/hairstyle_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/home_viewmodel.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onBook});

  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) =>
            HomeViewModel(context.read<SalonRepository>())..load(),
        child: _HomeContent(onBook: onBook),
      );
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.onBook});

  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;
    return Consumer<HomeViewModel>(
      builder: (context, model, _) => Scaffold(
        backgroundColor: AppColors.background,
        body: model.isLoading
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 48 : 16,
                        24,
                        isDesktop ? 48 : 16,
                        32,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1240),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Hero(model: model, onBook: onBook),
                              const SizedBox(height: 64),
                              _SectionTitle(
                                eyebrow: 'BỘ SƯU TẬP',
                                title: 'Kiểu tóc nam thịnh hành',
                                action: 'Xem tất cả',
                              ),
                              const SizedBox(height: 18),
                              _StylesGrid(
                                styles: model.hairstyles,
                                isDesktop: isDesktop,
                              ),
                              const SizedBox(height: 64),
                              _SectionTitle(
                                eyebrow: 'DỊCH VỤ',
                                title: 'Chọn gói phù hợp với bạn',
                                action: '',
                              ),
                              const SizedBox(height: 18),
                              TextField(
                                onChanged: model.searchServices,
                                decoration: const InputDecoration(
                                  hintText: 'Tìm dịch vụ...',
                                  prefixIcon: Icon(Icons.search),
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (model.error != null)
                                _ErrorBox(message: model.error!)
                              else if (model.filteredServices.isEmpty)
                                const _EmptyBox(
                                  'Không tìm thấy dịch vụ phù hợp.',
                                )
                              else
                                _ServicesGrid(
                                  services: model.filteredServices,
                                  isDesktop: isDesktop,
                                  onBook: onBook,
                                ),
                              const SizedBox(height: 64),
                              _ShopInfo(model: model),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.model, required this.onBook});

  final HomeViewModel model;
  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Container(
      constraints: const BoxConstraints(minHeight: 440),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: isWide
          ? Row(
              children: [
                Expanded(
                    flex: 6, child: _HeroCopy(model: model, onBook: onBook)),
                Expanded(
                  flex: 5,
                  child: _HeroVisual(
                    barberCount: model.barbers.length,
                    serviceCount: model.services.length,
                  ),
                ),
              ],
            )
          : Column(
              children: [
                _HeroCopy(model: model, onBook: onBook),
                _HeroVisual(
                  barberCount: model.barbers.length,
                  serviceCount: model.services.length,
                ),
              ],
            ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.model, required this.onBook});

  final HomeViewModel model;
  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'SẢN PHẨM & PHONG CÁCH',
              style: TextStyle(
                color: AppColors.gold,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Phong cách của bạn,\nđược tạo nên riêng',
              style: TextStyle(
                color: Colors.white,
                fontSize: 42,
                height: 1.08,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '${model.shopInfo.address}\nGiờ mở cửa: ${model.shopInfo.openTime} – ${model.shopInfo.closeTime}',
              style: const TextStyle(
                color: Color(0xFFD7D7D0),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => onBook(null),
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Đặt lịch ngay'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: Colors.white,
                minimumSize: const Size(190, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ],
        ),
      );
}

class _HeroVisual extends StatelessWidget {
  const _HeroVisual({
    required this.barberCount,
    required this.serviceCount,
  });

  final int barberCount;
  final int serviceCount;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 420),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB4A66F), Color(0xFF6D633D)],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 28,
              right: 28,
              bottom: 32,
              child: _StatsRow(
                barberCount: barberCount,
                serviceCount: serviceCount,
              ),
            ),
            const Icon(Icons.person_outline, size: 190, color: Colors.white24),
          ],
        ),
      );
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.barberCount,
    required this.serviceCount,
  });

  final int barberCount;
  final int serviceCount;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceAround,
        runAlignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          _Stat(value: '$barberCount', label: 'Thợ chuyên môn'),
          _Stat(value: '$serviceCount', label: 'Gói dịch vụ'),
          _Stat(value: '10 phút', label: 'Giữ chỗ'),
        ],
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.eyebrow,
    required this.title,
    required this.action,
  });

  final String eyebrow;
  final String title;
  final String action;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: const TextStyle(
                    color: AppColors.goldDark,
                    fontSize: 11,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (action.isNotEmpty)
            TextButton(onPressed: () {}, child: Text('$action →')),
        ],
      );
}

class _StylesGrid extends StatelessWidget {
  const _StylesGrid({required this.styles, required this.isDesktop});

  final List<HairstyleModel> styles;
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    if (styles.isEmpty) return const _EmptyBox('Chưa cập nhật kiểu tóc.');
    final crossAxisCount = isDesktop ? 3 : 1;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: styles.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: isDesktop ? 1.25 : 1.7,
      ),
      itemBuilder: (context, index) {
        final style = styles[index];
        return _StyleCard(style: style);
      },
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.style});

  final HairstyleModel style;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: AppColors.surfaceSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.face_retouching_natural,
                  color: AppColors.goldDark),
            ),
            const Spacer(),
            Text(
              style.name,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text(
              style.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
}

class _ServicesGrid extends StatelessWidget {
  const _ServicesGrid({
    required this.services,
    required this.isDesktop,
    required this.onBook,
  });

  final List<ServiceModel> services;
  final bool isDesktop;
  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final count = isDesktop ? 3 : 1;
          final spacing = 14.0;
          final cardWidth =
              (constraints.maxWidth - spacing * (count - 1)) / count;
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: services
                .map(
                  (service) => SizedBox(
                    width: cardWidth,
                    child: _ServiceCard(
                      service: service,
                      onBook: onBook,
                    ),
                  ),
                )
                .toList(),
          );
        },
      );
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onBook});

  final ServiceModel service;
  final void Function(String? serviceId) onBook;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 248),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.surfaceSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.content_cut, color: AppColors.goldDark),
            ),
            const SizedBox(height: 18),
            Text(
              service.name,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              service.description.isEmpty
                  ? 'Chăm sóc tóc chuyên sâu, tư vấn tạo kiểu theo khuôn mặt.'
                  : service.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    service.requiresConsultation
                        ? 'Giá sau khi tư vấn'
                        : formatVnd(service.price),
                    style: const TextStyle(
                      color: AppColors.goldDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => onBook(service.id),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.surfaceSoft,
                    foregroundColor: AppColors.ink,
                  ),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ],
        ),
      );
}

class _ShopInfo extends StatelessWidget {
  const _ShopInfo({required this.model});

  final HomeViewModel model;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 18,
          children: [
            SizedBox(
              width: 520,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ĐỊA ĐIỂM',
                    style: TextStyle(
                      color: AppColors.gold,
                      letterSpacing: 2,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    model.shopInfo.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${model.shopInfo.address}\nHotline: ${model.shopInfo.hotline}',
                    style: const TextStyle(
                      color: Color(0xFFD7D7D0),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.call_outlined, color: Colors.white),
              label: const Text(
                'Liên hệ tiệm',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(message),
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withAlpha(18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(message, style: const TextStyle(color: AppColors.error)),
      );
}
