import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/barber_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/time_slot_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/admin_viewmodel.dart';
import '../../view_models/auth_viewmodel.dart';
import 'appointment_form_dialog.dart';
import 'products_management_screen.dart';
import 'pricing_management_screen.dart';
import 'scan_screen.dart';

/// Màn hình Quản trị Barber (TV4): thống kê doanh thu, tìm kiếm / quét QR mã
/// đặt lịch, lọc theo nhóm trạng thái và xử lý đơn (xác nhận, từ chối, hoàn
/// thành, khách vắng, đã hoàn tiền).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final AdminViewModel _vm;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _vm = AdminViewModel(context.read<AppointmentRepository>())..start();
  }

  @override
  void dispose() {
    _vm.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _runAction(
    Future<bool> Function() action,
    String successMessage,
  ) async {
    final ok = await action();
    if (!mounted) return;
    _showSnack(
      ok
          ? successMessage
          : (_vm.error ?? 'Thao tác thất bại. Vui lòng thử lại.'),
    );
  }

  Future<void> _reject(AppointmentModel appointment) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (reason == null || !mounted) return;
    await _runAction(
      () => _vm.reject(appointment.id, reason),
      'Đã từ chối lịch ${appointment.bookingCode}.',
    );
  }

  Future<void> _openScanner() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScanScreen()),
    );
    if (!mounted || code == null) return;
    final cleaned = code.trim();
    if (cleaned.isEmpty) return;
    _searchController.text = cleaned;
    _searchController.selection =
        TextSelection.collapsed(offset: cleaned.length);
    _vm.setSearchQuery(cleaned);
    _showSnack('Đã quét mã: $cleaned');
  }

  Future<void> _openAppointmentForm([AppointmentModel? existing]) async {
    final salon = context.read<SalonRepository>();
    List<ServiceModel> services;
    List<BarberModel> barbers;
    List<TimeSlotModel> slots;
    try {
      services = await salon.getServices();
      barbers = await salon.getBarbers();
      slots = await salon.getTimeSlots();
    } catch (_) {
      if (mounted) {
        _showSnack('Không tải được dữ liệu dịch vụ / thợ. Vui lòng thử lại.');
      }
      return;
    }
    if (!mounted) return;
    final result = await showDialog<AppointmentModel>(
      context: context,
      builder: (_) => AppointmentFormDialog(
        services: existing == null
            ? services
            : _withExistingServices(services, existing),
        barbers: barbers,
        timeSlots: slots,
        appointment: existing,
      ),
    );
    if (result == null || !mounted) return;
    final ok = await _vm.saveAppointment(result);
    if (!mounted) return;
    _showSnack(ok
        ? (existing == null
            ? 'Đã thêm lịch ${result.bookingCode}.'
            : 'Đã cập nhật lịch ${result.bookingCode}.')
        : (_vm.error ?? 'Không lưu được lịch hẹn. Vui lòng thử lại.'));
  }

  /// Giữ lại dịch vụ đã đặt kể cả khi quản trị viên đã ẩn/xoá khỏi bảng giá.
  List<ServiceModel> _withExistingServices(
      List<ServiceModel> services, AppointmentModel existing) {
    final result = List<ServiceModel>.of(services);
    for (final item in existing.items) {
      final id = (item['serviceId'] ?? '').toString();
      if (id.isEmpty || result.any((s) => s.id == id)) continue;
      result.add(ServiceModel(
        id: id,
        name: (item['name'] ?? id).toString(),
        description: '',
        category: '',
        durationMinutes: (item['durationMinutes'] is num)
            ? (item['durationMinutes'] as num).toInt()
            : 0,
        price: (item['price'] is num) ? (item['price'] as num).toInt() : 0,
      ));
    }
    return result;
  }

  Future<void> _deleteAppointment(AppointmentModel appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Xoá lịch hẹn?'),
        content: Text(
          'Lịch ${appointment.bookingCode} của ${appointment.customerName} sẽ bị xoá vĩnh viễn và khung giờ được giải phóng.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xoá lịch'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await _vm.deleteAppointment(appointment.id);
    if (!mounted) return;
    _showSnack(ok
        ? 'Đã xoá lịch ${appointment.bookingCode}.'
        : (_vm.error ?? 'Không xoá được lịch hẹn. Vui lòng thử lại.'));
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Đăng xuất?'),
        content: const Text(
          'Bạn sẽ quay lại màn hình đăng nhập và cần đăng nhập lại để tiếp tục quản trị.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<AuthViewModel>().signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quản trị Sigma'),
        actions: [
          IconButton(
            tooltip: 'Quản lý bảng giá dịch vụ',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const PricingManagementScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Quản lý sản phẩm',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const ProductsManagementScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Quét mã QR',
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: _openScanner,
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAppointmentForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm lịch hẹn'),
      ),
      body: AnimatedBuilder(
        animation: _vm,
        builder: (context, _) {
          if (!_vm.isReady) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  _vm.error ?? 'Chưa cấu hình bộ lưu trữ lịch hẹn.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            );
          }
          final visible = _vm.visibleAppointments;
          final initialLoading = _vm.isLoading && _vm.appointments.isEmpty;
          final initialError =
              _vm.error != null && _vm.appointments.isEmpty && !_vm.isLoading;
          final inlineError =
              _vm.listError != null && _vm.appointments.isNotEmpty;

          return RefreshIndicator(
            color: AppColors.brand,
            backgroundColor: AppColors.surface,
            onRefresh: _vm.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _RevenueCard(vm: _vm),
                const SizedBox(height: 16),
                _SearchRow(
                  controller: _searchController,
                  onChanged: _vm.setSearchQuery,
                  onClear: () {
                    _searchController.clear();
                    _vm.clearSearch();
                  },
                  onScan: _openScanner,
                ),
                const SizedBox(height: 12),
                _StatusFilterBar(vm: _vm),
                const SizedBox(height: 14),
                if (inlineError) ...[
                  _MessageCard(
                    icon: Icons.wifi_off_rounded,
                    title: 'Không thể cập nhật danh sách lịch hẹn',
                    message: _vm.listError!,
                    actionLabel: 'Thử lại',
                    onAction: _vm.retry,
                  ),
                  const SizedBox(height: 12),
                ],
                if (initialLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (initialError)
                  _MessageCard(
                    icon: Icons.wifi_off_rounded,
                    title: 'Không thể tải danh sách lịch hẹn',
                    message: _vm.error!,
                    actionLabel: 'Thử lại',
                    onAction: _vm.retry,
                  )
                else if (visible.isEmpty)
                  _MessageCard(
                    icon: _vm.hasSearch
                        ? Icons.search_off_rounded
                        : Icons.inbox_outlined,
                    title: _vm.hasSearch
                        ? 'Không tìm thấy đơn phù hợp'
                        : 'Chưa có đơn trong nhóm này',
                    message: _vm.hasSearch
                        ? 'Không có mã đặt lịch nào khớp "${_vm.searchQuery}" trong nhóm ${_vm.statusFilter.label}. Thử mã khác hoặc xóa tìm kiếm.'
                        : 'Các đơn ở trạng thái "${_vm.statusFilter.label}" sẽ hiển thị tại đây.',
                    actionLabel: _vm.hasSearch ? 'Xóa tìm kiếm' : null,
                    onAction: _vm.hasSearch
                        ? () {
                            _searchController.clear();
                            _vm.clearSearch();
                          }
                        : null,
                  )
                else
                  ...visible.map(
                    (appointment) => _AppointmentCard(
                      key: ValueKey(
                        appointment.id.isNotEmpty
                            ? appointment.id
                            : appointment.bookingCode,
                      ),
                      appointment: appointment,
                      busy: _vm.isBusy(appointment.id),
                      onConfirm: () => _runAction(
                        () => _vm.confirm(appointment.id),
                        'Đã xác nhận lịch ${appointment.bookingCode}.',
                      ),
                      onReject: () => _reject(appointment),
                      onComplete: () => _runAction(
                        () => _vm.complete(appointment.id),
                        'Đã hoàn thành lịch ${appointment.bookingCode}.',
                      ),
                      onNoShow: () => _runAction(
                        () => _vm.markNoShow(appointment.id),
                        'Đã đánh dấu khách vắng cho lịch ${appointment.bookingCode}.',
                      ),
                      onMarkRefunded: () => _runAction(
                        () => _vm.markRefunded(appointment.id),
                        'Đã xác nhận hoàn tiền cho lịch ${appointment.bookingCode}.',
                      ),
                      onEdit: () => _openAppointmentForm(appointment),
                      onDelete: () => _deleteAppointment(appointment),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Thẻ thống kê doanh thu
// ---------------------------------------------------------------------------

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({required this.vm});

  final AdminViewModel vm;

  @override
  Widget build(BuildContext context) {
    final range = vm.revenueRange;
    final sameDay = range.from.year == range.to.year &&
        range.from.month == range.to.month &&
        range.from.day == range.to.day;
    final rangeLabel = sameDay
        ? formatDate(range.from)
        : '${formatDate(range.from)} – ${formatDate(range.to)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.sand, AppColors.surface],
        ),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded,
                  color: AppColors.brand, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'THỐNG KÊ DOANH THU',
                  style: TextStyle(
                    color: AppColors.brand,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Làm mới doanh thu',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.refresh_rounded,
                    color: AppColors.muted, size: 20),
                onPressed: vm.isRevenueLoading ? null : vm.loadRevenue,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: RevenuePeriod.values
                .map(
                  (period) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: period == RevenuePeriod.thisMonth ? 0 : 6,
                      ),
                      child: _PeriodButton(
                        label: period.label,
                        selected: vm.revenuePeriod == period,
                        onTap: () => vm.setRevenuePeriod(period),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          if (vm.isRevenueLoading)
            const Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                SizedBox(width: 10),
                Text(
                  'Đang tính doanh thu...',
                  style: TextStyle(color: AppColors.muted, fontSize: 13.5),
                ),
              ],
            )
          else if (vm.revenueError != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: AppColors.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Không tải được doanh thu: ${vm.revenueError}',
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatVnd(vm.revenue),
                style: const TextStyle(
                  color: AppColors.brand,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded,
                  size: 12, color: AppColors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$rangeLabel · Doanh thu từ các đơn đã hoàn thành',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brand : AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.brand : AppColors.line,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? AppColors.onBrand : AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tìm kiếm & quét QR
// ---------------------------------------------------------------------------

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tìm theo mã đặt lịch (DLxxxxxx)',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClear,
                    ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Quét QR',
          child: SizedBox(
            width: 52,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(52, 52),
              ),
              onPressed: onScan,
              child: const Icon(Icons.qr_code_scanner_rounded, size: 24),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Thanh lọc trạng thái
// ---------------------------------------------------------------------------

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.vm});

  final AdminViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: AdminStatusFilter.values
            .map(
              (filter) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _StatusFilterChip(
                  label: filter.label,
                  count: vm.countFor(filter),
                  selected: vm.statusFilter == filter,
                  onTap: () => vm.setStatusFilter(filter),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brand : AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? AppColors.brand : AppColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.onBrand : AppColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.onBrand.withValues(alpha: 0.14)
                      : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? AppColors.onBrand : AppColors.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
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

// ---------------------------------------------------------------------------
// Thẻ đơn đặt lịch
// ---------------------------------------------------------------------------

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    super.key,
    required this.appointment,
    required this.busy,
    required this.onConfirm,
    required this.onReject,
    required this.onComplete,
    required this.onNoShow,
    required this.onMarkRefunded,
    required this.onEdit,
    required this.onDelete,
  });

  final AppointmentModel appointment;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onReject;
  final VoidCallback onComplete;
  final VoidCallback onNoShow;
  final VoidCallback onMarkRefunded;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final item = appointment;
    final meta = _statusMeta(item.status);
    final isFull = item.paymentOption == 'full';
    final showRemaining =
        item.status == 'pending' || item.status == 'confirmed';
    final paymentText = isFull
        ? 'CK ĐỦ 100%'
        : showRemaining
            ? 'CỌC 30% • Thu thêm ${formatVnd(item.remainingAmount)}'
            : 'CỌC 30%';
    final paymentColor = isFull ? AppColors.success : const Color(0xFFFFB74D);
    final serviceItems = item.items
        .where((entry) => (entry['name']?.toString() ?? '').trim().isNotEmpty)
        .toList();
    final cancelReason = item.cancelReason?.trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mã đặt lịch + trạng thái
          Row(
            children: [
              Expanded(
                child: Text(
                  item.bookingCode,
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: meta.color.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  meta.label,
                  style: TextStyle(
                    color: meta.color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InfoLine(
            icon: Icons.person_outline_rounded,
            text: item.customerPhone.trim().isEmpty
                ? item.customerName
                : '${item.customerName} · ${item.customerPhone}',
            emphasize: true,
          ),
          const SizedBox(height: 5),
          _InfoLine(
            icon: Icons.content_cut_rounded,
            text: item.barberName.trim().isEmpty
                ? 'Chưa rõ thợ'
                : item.barberName,
          ),
          const SizedBox(height: 5),
          _InfoLine(
            icon: Icons.event_outlined,
            text:
                '${_displayDate(item.date)} · ${item.timeSlot} - ${item.endTime}',
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 10),
          if (serviceItems.isEmpty)
            const Text(
              'Chưa có thông tin gói dịch vụ.',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            )
          else
            ...serviceItems.map(
              (entry) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(
                  children: [
                    const Text(
                      '• ',
                      style: TextStyle(
                        color: AppColors.brand,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        entry['name']?.toString() ?? '',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (entry['price'] is num)
                      Text(
                        formatVnd(entry['price'] as num),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          // Nhãn thanh toán nổi bật
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: paymentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: paymentColor.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isFull ? Icons.verified_rounded : Icons.payments_outlined,
                      size: 18,
                      color: paymentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        paymentText,
                        style: TextStyle(
                          color: paymentColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Tổng đơn ${formatVnd(item.totalPrice)} · Đã chuyển ${formatVnd(item.paidAmount)}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Sửa'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              TextButton.icon(
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline, size: 17),
                label: const Text('Xoá'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          if (cancelReason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 14, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Lý do: $cancelReason',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (item.status == 'cancelled' &&
              item.refundStatus == 'refund_pending') ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.undo_rounded,
                          size: 18, color: AppColors.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cần hoàn cho khách: ${formatVnd(item.refundAmount)}',
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: busy ? null : onMarkRefunded,
                      icon: const Icon(Icons.price_check_rounded, size: 18),
                      label: const Text('Đã hoàn tiền'),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (item.status == 'cancelled' &&
              item.refundStatus == 'refunded') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    size: 16, color: AppColors.success),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Đã hoàn tiền ${formatVnd(item.refundAmount)}',
                    style: const TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (busy) ...[
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 10),
                Text(
                  'Đang xử lý...',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ] else if (item.status == 'pending') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: onReject,
                      child: const Text('Từ chối'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: onConfirm,
                      child: const Text('Xác nhận'),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (item.status == 'confirmed') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: onNoShow,
                      child: const Text('Khách vắng'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: onComplete,
                      child: const Text('Hoàn thành'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    this.emphasize = false,
  });

  final IconData icon;
  final String text;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.muted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: emphasize ? AppColors.ink : AppColors.muted,
              fontSize: emphasize ? 13.5 : 12.5,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Dialog từ chối
// ---------------------------------------------------------------------------

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  static const List<String> _presetReasons = [
    'Chưa nhận được tiền',
    'Sai nội dung CK',
  ];

  String _selected = _presetReasons.first;
  bool _isCustom = false;
  String? _error;
  final _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _select(String reason, {bool custom = false}) {
    setState(() {
      _selected = reason;
      _isCustom = custom;
      _error = null;
    });
  }

  void _submit() {
    final reason = _isCustom ? _customController.text.trim() : _selected;
    if (reason.isEmpty) {
      setState(() => _error = _isCustom
          ? 'Vui lòng nhập lý do từ chối.'
          : 'Vui lòng chọn lý do từ chối.');
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Từ chối lịch hẹn'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chọn nhanh lý do từ chối:',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            ..._presetReasons.map(
              (reason) => _ReasonOption(
                label: reason,
                selected: !_isCustom && _selected == reason,
                onTap: () => _select(reason),
              ),
            ),
            _ReasonOption(
              label: 'Lý do khác',
              selected: _isCustom,
              onTap: () => _select('', custom: true),
            ),
            if (_isCustom) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _customController,
                maxLines: 2,
                autofocus: true,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(
                  hintText: 'Nhập lý do khác...',
                  isDense: true,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.onBrand,
          ),
          onPressed: _submit,
          child: const Text('Từ chối'),
        ),
      ],
    );
  }
}

class _ReasonOption extends StatelessWidget {
  const _ReasonOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.sand : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppColors.brand : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 19,
                  color: selected ? AppColors.brand : AppColors.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty / error state
// ---------------------------------------------------------------------------

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Icon(icon, size: 44, color: AppColors.brand),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 15.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tiện ích hiển thị
// ---------------------------------------------------------------------------

String _displayDate(String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  return parsed == null ? raw : formatDate(parsed);
}

({String label, Color color}) _statusMeta(String status) => switch (status) {
      'pending' => (label: 'Chờ xác nhận', color: AppColors.brand),
      'confirmed' => (
          label: 'Đã xác nhận',
          color: const Color(0xFF64B5F6),
        ),
      'completed' => (label: 'Hoàn thành', color: AppColors.success),
      'cancelled' => (label: 'Đã hủy', color: AppColors.muted),
      'no_show' => (label: 'Khách vắng', color: AppColors.error),
      _ => (label: status, color: AppColors.muted),
    };
