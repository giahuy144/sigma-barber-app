import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/pricing_utils.dart';
import '../../core/utils/slot_utils.dart';
import '../../data/models/barber_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/booking_viewmodel.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Màn hình Đặt lịch (TV3) — độc lập, tối ưu mobile theo theme V6.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, this.preselectedServiceId});

  /// Gói dịch vụ tick sẵn (ưu tiên hơn `RouteSettings.arguments`).
  final String? preselectedServiceId;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late final BookingViewModel _viewModel;
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _note = TextEditingController();

  static const List<String> _weekdayLabels = [
    'T2',
    'T3',
    'T4',
    'T5',
    'T6',
    'T7',
    'CN',
  ];

  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthViewModel>().user;
    _name.text = user?.fullName ?? '';
    _phone.text = user?.phone ?? '';
    _email.text = user?.email ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    // ModalRoute.of(context) chỉ an toàn sau khi initState hoàn tất.
    _viewModel = BookingViewModel(
      context.read<SalonRepository>(),
      context.read<BookingRepository>(),
      preselectedServiceId: _resolvePreselectedServiceId(),
    );
    _viewModel.load();
  }

  /// Lấy `preselectedServiceId` từ constructor, hoặc từ `RouteSettings.arguments`
  /// (dạng `Map` hoặc `String`).
  String? _resolvePreselectedServiceId() {
    if (widget.preselectedServiceId != null &&
        widget.preselectedServiceId!.trim().isNotEmpty) {
      return widget.preselectedServiceId!.trim();
    }
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && args.trim().isNotEmpty) return args.trim();
    if (args is Map) {
      final value = args['preselectedServiceId'] ?? args['serviceId'];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _note.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final vm = _viewModel;
    final String? selectionError;
    if (vm.selectedServices.isEmpty) {
      selectionError = 'Vui lòng chọn ít nhất một gói dịch vụ.';
    } else if (vm.selectedBarber == null) {
      selectionError = 'Vui lòng chọn thợ cắt.';
    } else if (vm.selectedTime == null) {
      selectionError = vm.selectedBarber == null
          ? 'Vui lòng chọn thợ cắt.'
          : 'Vui lòng chọn khung giờ còn trống.';
    } else if (vm.paymentOption == null) {
      selectionError = 'Vui lòng chọn phương án thanh toán.';
    } else {
      selectionError = null;
    }
    if (selectionError != null) {
      _showSnack(selectionError);
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showSnack('Vui lòng kiểm tra lại thông tin liên hệ.');
      return;
    }
    final auth = context.read<AuthViewModel>();
    final id = await vm.createHold(
      user: auth.user,
      fullName: _name.text,
      phone: _phone.text,
      email: _email.text,
      note: _note.text,
    );
    if (!mounted) return;
    if (id == null) {
      _showSnack(vm.error ?? 'Không thể tạo giữ chỗ. Vui lòng thử lại.');
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đặt lịch thành công'),
        duration: Duration(seconds: 2),
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return PublicLayout(
      currentRoute: '/booking',
      showFooter: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: AnimatedBuilder(
            animation: _viewModel,
            builder: (context, _) {
              final vm = _viewModel;
              if (vm.isLoading && vm.services.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (vm.error != null && vm.services.isEmpty) {
                return _BookingErrorState(
                  message: vm.error!,
                  onRetry: vm.load,
                );
              }
              return Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.brand,
                      backgroundColor: AppColors.surface,
                      onRefresh: () async {
                        if (vm.selectedBarberId != null) {
                          vm.refreshSlots();
                        } else {
                          await vm.load();
                        }
                      },
                      // Dùng SingleChildScrollView để Form không bị unmount khi
                      // cuộn ra khỏi vùng nhìn (nếu không, validate() sẽ mất field
                      // và trả về false dù thông tin hợp lệ).
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _SectionHeader(
                              step: '1',
                              title: 'Chọn gói dịch vụ',
                              subtitle:
                                  'Có thể chọn nhiều gói — tổng thời lượng dùng để tính khung giờ liên tiếp.',
                            ),
                            const SizedBox(height: 10),
                            ...vm.services.map(
                              (service) => _ServiceChoiceCard(
                                service: service,
                                selected:
                                    vm.selectedServiceIds.contains(service.id),
                                onTap: () => vm.toggleService(service.id),
                              ),
                            ),
                            const SizedBox(height: 22),
                            const _SectionHeader(
                              step: '2',
                              title: 'Chọn thợ cắt',
                              subtitle: 'Vui lòng chọn thợ bạn muốn phục vụ.',
                            ),
                            const SizedBox(height: 10),
                            ...vm.barbers.map(
                              (barber) => _BarberChoiceCard(
                                barber: barber,
                                selected: barber.id == vm.selectedBarberId,
                                onTap: () => vm.selectBarber(barber.id),
                              ),
                            ),
                            const SizedBox(height: 22),
                            _SectionHeader(
                              step: '3',
                              title: 'Chọn ngày',
                              subtitle:
                                  'Đặt trước tối đa ${BookingViewModel.maxAdvanceDays} ngày. Ngày nghỉ của tiệm bị vô hiệu hóa.',
                            ),
                            const SizedBox(height: 10),
                            _DateStrip(
                              dates: vm.selectableDates,
                              selectedDate: vm.selectedDate,
                              isEnabled: vm.isDateEnabled,
                              isClosed: vm.isDateClosed,
                              weekdayLabels: _weekdayLabels,
                              onSelect: vm.selectDate,
                            ),
                            const SizedBox(height: 22),
                            _SectionHeader(
                              step: '4',
                              title: 'Chọn khung giờ',
                              subtitle: vm.totalMinutes > 0
                                  ? 'Cần ${vm.requiredSlots} khung liên tiếp cho ${vm.totalMinutes} phút.'
                                  : 'Khung giờ mở từ ${vm.openTime} đến ${vm.closeTime}.',
                            ),
                            const SizedBox(height: 10),
                            _TimeGrid(
                              vm: vm,
                              onSelect: (time) => vm.selectTime(time),
                            ),
                            const SizedBox(height: 22),
                            const _SectionHeader(
                              step: '5',
                              title: 'Thông tin khách hàng',
                              subtitle:
                                  'Đã tự động điền từ tài khoản của bạn — có thể chỉnh sửa nếu cần.',
                            ),
                            const SizedBox(height: 10),
                            Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  TextFormField(
                                    controller: _name,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Họ tên',
                                      prefixIcon:
                                          Icon(Icons.person_outline_rounded),
                                    ),
                                    validator: (value) =>
                                        (value?.trim().isEmpty ?? true)
                                            ? 'Vui lòng nhập họ tên.'
                                            : null,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _phone,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Số điện thoại',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                    ),
                                    validator: (value) => RegExp(r'^0\d{9}$')
                                            .hasMatch(value?.trim() ?? '')
                                        ? null
                                        : 'Số điện thoại không hợp lệ (10 số, bắt đầu bằng 0).',
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Email (không bắt buộc)',
                                      prefixIcon:
                                          Icon(Icons.mail_outline_rounded),
                                    ),
                                    validator: (value) {
                                      final email = value?.trim() ?? '';
                                      if (email.isEmpty) return null;
                                      return RegExp(
                                                  r'^[\w.+-]+@[\w-]+\.[\w.-]+$')
                                              .hasMatch(email)
                                          ? null
                                          : 'Email không hợp lệ.';
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _note,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Ghi chú (không bắt buộc)',
                                      hintText:
                                          'Ví dụ: cắt ngắn hai bên, để dài phần trên...',
                                      alignLabelWithHint: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            const _SectionHeader(
                              step: '6',
                              title: 'Tổng kết & thanh toán',
                              subtitle:
                                  'Chọn phương án thanh toán trước khi tiếp tục sang mã VietQR.',
                            ),
                            const SizedBox(height: 10),
                            _SummaryCard(vm: vm),
                            const SizedBox(height: 12),
                            _PaymentOptionCard(
                              title: 'Chuyển khoản toàn bộ (100%)',
                              description:
                                  'Chuyển trước ${formatVnd(vm.totalPrice)} qua VietQR.',
                              icon: Icons.account_balance_wallet_outlined,
                              selected: vm.paymentOption == kPaymentOptionFull,
                              onTap: () =>
                                  vm.selectPaymentOption(kPaymentOptionFull),
                            ),
                            const SizedBox(height: 10),
                            _PaymentOptionCard(
                              title: 'Đặt cọc trước 30%',
                              description:
                                  'Cọc ${formatVnd(vm.pricing.depositAmount)} · Còn lại ${formatVnd(vm.totalPrice - vm.pricing.depositAmount)} thanh toán tại tiệm.',
                              icon: Icons.savings_outlined,
                              selected:
                                  vm.paymentOption == kPaymentOptionDeposit30,
                              onTap: () => vm
                                  .selectPaymentOption(kPaymentOptionDeposit30),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _BottomActionBar(
                    vm: vm,
                    onSubmit: vm.isSubmitting ? null : _submit,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Các khối giao diện
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.step,
    required this.title,
    required this.subtitle,
  });

  final String step;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.sand,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.6)),
          ),
          child: Text(
            step,
            style: const TextStyle(
              color: AppColors.brand,
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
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

class _ServiceChoiceCard extends StatelessWidget {
  const _ServiceChoiceCard({
    required this.service,
    required this.selected,
    required this.onTap,
  });

  final ServiceModel service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppColors.sand : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.brand : AppColors.line,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                LocalAssetImage(
                  imagePath: service.imageUrl,
                  width: 54,
                  height: 54,
                  borderRadius: BorderRadius.circular(10),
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
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      if (service.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          service.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 2,
                        children: [
                          Text(
                            formatVnd(service.price),
                            style: const TextStyle(
                              color: AppColors.brand,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.schedule_rounded,
                                  size: 13, color: AppColors.muted),
                              const SizedBox(width: 4),
                              Text(
                                '${service.durationMinutes} phút',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Checkbox(
                  value: selected,
                  onChanged: (_) => onTap(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarberChoiceCard extends StatelessWidget {
  const _BarberChoiceCard({
    required this.barber,
    required this.selected,
    required this.onTap,
  });

  final BarberModel barber;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppColors.sand : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.brand : AppColors.line,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                LocalAssetImage(
                  imagePath: barber.avatarUrl,
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(24),
                  fallbackIcon: Icons.person_outline_rounded,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        barber.name,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      if (barber.specialty.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          barber.specialty,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.brand : AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateStrip extends StatelessWidget {
  const _DateStrip({
    required this.dates,
    required this.selectedDate,
    required this.isEnabled,
    required this.isClosed,
    required this.weekdayLabels,
    required this.onSelect,
  });

  final List<DateTime> dates;
  final DateTime selectedDate;
  final bool Function(DateTime) isEnabled;
  final bool Function(DateTime) isClosed;
  final List<String> weekdayLabels;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dates.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final day = dates[index];
          final selected = DateUtils.isSameDay(day, selectedDate);
          final enabled = isEnabled(day);
          final closed = isClosed(day);
          final weekday = weekdayLabels[day.weekday - 1];
          final Color background;
          final Color foreground;
          if (selected) {
            background = AppColors.brand;
            foreground = AppColors.onBrand;
          } else if (!enabled) {
            background = AppColors.surfaceAlt;
            foreground = AppColors.muted.withValues(alpha: 0.6);
          } else {
            background = AppColors.surface;
            foreground = AppColors.ink;
          }
          return Opacity(
            opacity: enabled ? 1 : 0.75,
            child: Material(
              color: background,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: enabled ? () => onSelect(day) : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 58,
                  padding:
                      const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? AppColors.brand : AppColors.line,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        weekday,
                        style: TextStyle(
                          color: selected
                              ? AppColors.onBrand
                              : (enabled ? AppColors.muted : foreground),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          color: foreground,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        closed ? 'Nghỉ' : '${day.month}/${day.year % 100}',
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          color: selected
                              ? AppColors.onBrand
                              : (enabled ? AppColors.muted : foreground),
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimeGrid extends StatelessWidget {
  const _TimeGrid({required this.vm, required this.onSelect});

  final BookingViewModel vm;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final noBarber = vm.selectedBarberId == null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (noBarber)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 17, color: AppColors.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chọn thợ cắt ở mục 2 để xem khung giờ còn trống.',
                      style: TextStyle(
                        color: AppColors.brand.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: vm.timeGrid.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.25,
            ),
            itemBuilder: (context, index) {
              final time = vm.timeGrid[index];
              final availability = vm.availabilityFor(time);
              final selectable =
                  !noBarber && availability == SlotAvailability.available;
              final selected = vm.selectedTime == time && selectable;
              final Color background;
              final Color border;
              final Color foreground;
              if (selected) {
                background = AppColors.brand;
                border = AppColors.brand;
                foreground = AppColors.onBrand;
              } else if (!selectable) {
                background = AppColors.surfaceAlt;
                border = AppColors.line;
                foreground = AppColors.muted.withValues(alpha: 0.55);
              } else {
                background = AppColors.background;
                border = AppColors.line;
                foreground = AppColors.ink;
              }
              return Material(
                color: background,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: selectable ? () => onSelect(time) : null,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      time,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        decoration: !selectable
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _LegendDot(color: AppColors.background, label: 'Trống'),
              _LegendDot(color: AppColors.brand, label: 'Đang chọn'),
              _LegendDot(color: AppColors.surfaceAlt, label: 'Không khả dụng'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Ô xám bị khóa khi đã qua giờ (hôm nay), đang được giữ, đã đặt, hoặc không đủ số khung liên tiếp cho tổng thời lượng đã chọn.',
            style:
                TextStyle(color: AppColors.muted, fontSize: 11.5, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: AppColors.line),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.vm});

  final BookingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final services = vm.selectedServices;
    final barber = vm.selectedBarber;
    final end = vm.endTime;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chi tiết đơn đặt lịch',
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 10),
          if (services.isEmpty)
            const Text(
              'Chưa chọn gói dịch vụ.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            )
          else
            ...services.map(
              (service) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${service.name} (${service.durationMinutes}p)',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      formatVnd(service.price),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 20),
          _SummaryRow(
            label: 'Tổng tiền',
            value: formatVnd(vm.totalPrice),
            highlight: true,
          ),
          _SummaryRow(
            label: 'Tổng thời lượng',
            value: '${vm.totalMinutes} phút',
          ),
          _SummaryRow(
            label: 'Giờ kết thúc dự kiến',
            value: end ?? '--:--',
            highlight: end != null,
          ),
          _SummaryRow(
            label: 'Thợ cắt',
            value: barber?.name ?? 'Chưa chọn',
          ),
          _SummaryRow(
            label: 'Ngày & giờ',
            value: vm.selectedTime == null
                ? 'Chưa chọn giờ'
                : '${vm.selectedTime} · ${formatDate(vm.selectedDate)}',
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: highlight ? AppColors.ink : AppColors.muted,
                fontSize: 13,
                fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: highlight ? AppColors.brand : AppColors.ink,
                fontSize: highlight ? 16 : 13.5,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionCard extends StatelessWidget {
  const _PaymentOptionCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.sand : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.brand : AppColors.line,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.brand, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppColors.brand : AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.vm, required this.onSubmit});

  final BookingViewModel vm;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Tổng tiền',
                      style: TextStyle(color: AppColors.muted, fontSize: 11.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatVnd(vm.totalPrice),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.brand,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (vm.totalMinutes > 0)
                      Text(
                        '${vm.totalMinutes} phút'
                        '${vm.endTime != null ? ' · xong ${vm.endTime}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 3,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: onSubmit,
                    child: vm.isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onBrand,
                            ),
                          )
                        : const Text(
                            'Tiếp tục thanh toán',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingErrorState extends StatelessWidget {
  const _BookingErrorState({required this.message, required this.onRetry});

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
                size: 46, color: AppColors.muted),
            const SizedBox(height: 12),
            const Text(
              'Không thể tải dữ liệu đặt lịch',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 15,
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
