import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/payment_viewmodel.dart';

/// Màn hình thanh toán chuyển khoản qua VietQR động (TV2).
///
/// Nhận [appointmentId] của đơn đang giữ chỗ (`awaiting_payment`) qua
/// constructor hoặc `ModalRoute.of(context)?.settings.arguments`, hiển thị
/// VietQR + thông tin chuyển khoản + đồng hồ đếm ngược 10 phút.
class PaymentQrScreen extends StatefulWidget {
  const PaymentQrScreen({super.key, this.appointmentId = ''});

  final String appointmentId;

  @override
  State<PaymentQrScreen> createState() => _PaymentQrScreenState();
}

class _PaymentQrScreenState extends State<PaymentQrScreen> {
  PaymentViewModel? _viewModel;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final resolvedId = _resolveAppointmentId();
    final vm = PaymentViewModel(
      context.read<BookingRepository>(),
      resolvedId,
    )..load();
    _viewModel = vm;
    _loadHotline(vm);
  }

  String _resolveAppointmentId() {
    final direct = widget.appointmentId.trim();
    if (direct.isNotEmpty) return direct;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String) return args.trim();
    if (args is Map) {
      final value = args['appointmentId'];
      if (value != null) return value.toString().trim();
    }
    return '';
  }

  Future<void> _loadHotline(PaymentViewModel vm) async {
    try {
      final salon = context.read<SalonRepository>();
      final info = await salon.getShopInfo();
      vm.setShopHotline(info.hotline);
    } catch (_) {
      // Không chặn luồng thanh toán nếu chưa đọc được hotline.
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã sao chép $label: $text')),
    );
  }

  void _goToAppointments() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/main',
      arguments: 2,
      (route) => false,
    );
  }

  void _goToBooking() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/main',
      arguments: 1,
      (route) => false,
    );
  }

  Future<void> _confirmTransfer() async {
    final vm = _viewModel;
    if (vm == null) return;
    final ok = await vm.confirmTransfer();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(vm.error ?? 'Không thể gửi xác nhận chuyển khoản.'),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'Đã gửi xác nhận chuyển khoản. Vui lòng chờ Admin xác nhận lịch hẹn.'),
      ),
    );
    _goToAppointments();
  }

  Future<void> _cancelHold() async {
    final vm = _viewModel;
    if (vm == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hủy giữ chỗ?'),
        content: const Text(
          'Khung giờ đang giữ sẽ được mở lại cho khách khác. Bạn có chắc muốn hủy giữ chỗ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Không'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onBrand,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hủy giữ chỗ'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await vm.cancelHold();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vm.error ?? 'Không thể hủy giữ chỗ.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã hủy giữ chỗ.')),
    );
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    } else {
      _goToBooking();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = _viewModel;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Thanh toán chuyển khoản')),
      body: vm == null
          ? const Center(child: CircularProgressIndicator())
          : AnimatedBuilder(
              animation: vm,
              builder: (context, _) {
                if (vm.isLoading && vm.appointment == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final item = vm.appointment;
                if (item == null) {
                  return _MissingAppointment(
                    message: vm.error ??
                        'Không tìm thấy thông tin đơn giữ chỗ.',
                    onRetry: vm.load,
                  );
                }
                return _buildContent(context, vm, item);
              },
            ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PaymentViewModel vm,
    AppointmentModel item,
  ) {
    final isCancelled = item.status == 'cancelled' || item.status == 'no_show';
    final disableActions =
        vm.isBusy || vm.isExpired || vm.isAwaitingAdmin || isCancelled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _CountdownCard(item: item, viewModel: vm),
        const SizedBox(height: 14),
        _BookingBrief(item: item, amountToPay: vm.amountToPay),
        const SizedBox(height: 16),
        Text(
          'Quét mã VietQR để chuyển khoản',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        Center(
          child: _VietQrImage(
            url: vm.vietQrUrl,
            amountToPay: vm.amountToPay,
            transferContent: vm.transferContent,
            onCopyAccountNo: () => _copy(AppConstants.accountNo, 'số tài khoản'),
          ),
        ),
        const SizedBox(height: 16),
        _TransferInfoCard(
          amountToPay: vm.amountToPay,
          transferContent: vm.transferContent,
          onCopyAccountNo: () => _copy(AppConstants.accountNo, 'số tài khoản'),
          onCopyAmount: () => _copy('${vm.amountToPay}', 'số tiền'),
          onCopyContent: () => _copy(vm.transferContent, 'nội dung chuyển khoản'),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: disableActions ? null : _confirmTransfer,
            child: vm.isBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onBrand,
                    ),
                  )
                : const Text('Tôi đã chuyển khoản'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
            onPressed: vm.isBusy || isCancelled ? null : _cancelHold,
            child: const Text('Hủy giữ chỗ'),
          ),
        ),
        if (vm.isExpired || isCancelled) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _goToBooking,
            icon: const Icon(Icons.calendar_month_rounded, size: 18),
            label: const Text('Đặt lịch khác'),
          ),
        ],
        if (vm.isAwaitingAdmin) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _goToAppointments,
            icon: const Icon(Icons.event_note_rounded, size: 18),
            label: const Text('Xem lịch hẹn của tôi'),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Các khối UI
// ---------------------------------------------------------------------------

class _CountdownCard extends StatelessWidget {
  const _CountdownCard({required this.item, required this.viewModel});

  final AppointmentModel item;
  final PaymentViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    if (viewModel.isAwaitingAdmin) {
      return _BannerCard(
        icon: Icons.hourglass_top_rounded,
        color: AppColors.brand,
        title: 'Đã gửi xác nhận chuyển khoản',
        subtitle: 'Vui lòng chờ Admin kiểm tra và xác nhận lịch hẹn của bạn.',
      );
    }
    if (item.status == 'cancelled' || item.status == 'no_show') {
      return const _BannerCard(
        icon: Icons.cancel_outlined,
        color: AppColors.muted,
        title: 'Đơn giữ chỗ đã bị hủy',
        subtitle: 'Khung giờ này đã được mở lại. Bạn có thể đặt lịch mới.',
      );
    }
    if (viewModel.isExpired) {
      return const _BannerCard(
        icon: Icons.timer_off_outlined,
        color: AppColors.error,
        title: 'Hết hạn giữ chỗ',
        subtitle:
            'Đã hết 10 phút giữ chỗ. Vui lòng quay lại để chọn khung giờ khác.',
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.sand,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_outlined, color: AppColors.brand, size: 28),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thời gian giữ chỗ còn lại',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Hoàn tất chuyển khoản trước khi hết giờ',
                  style: TextStyle(color: AppColors.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatCountdown(viewModel.remaining),
            style: const TextStyle(
              color: AppColors.brand,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12.5,
                    height: 1.35,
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

class _BookingBrief extends StatelessWidget {
  const _BookingBrief({required this.item, required this.amountToPay});

  final AppointmentModel item;
  final int amountToPay;

  @override
  Widget build(BuildContext context) {
    final optionLabel = item.paymentOption == 'deposit_30'
        ? 'Đặt cọc 30%'
        : 'Chuyển khoản 100%';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mã đặt lịch · ${item.bookingCode}',
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Text(
                optionLabel,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${item.timeSlot} · ${item.date} · ${item.barberName}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Số tiền cần chuyển',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ),
              Text(
                formatVnd(amountToPay),
                style: const TextStyle(
                  color: AppColors.brand,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ảnh VietQR động; tự động fallback sang thẻ thông tin STK dạng chữ khi
/// ảnh lỗi / mất mạng.
class _VietQrImage extends StatelessWidget {
  const _VietQrImage({
    required this.url,
    required this.amountToPay,
    required this.transferContent,
    required this.onCopyAccountNo,
  });

  final String url;
  final int amountToPay;
  final String transferContent;
  final VoidCallback onCopyAccountNo;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        url,
        width: 250,
        height: 250,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => _BankFallbackCard(
          amountToPay: amountToPay,
          transferContent: transferContent,
          onCopyAccountNo: onCopyAccountNo,
        ),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: 250,
            height: 250,
            color: AppColors.surface,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(),
          );
        },
      ),
    );
  }
}

class _BankFallbackCard extends StatelessWidget {
  const _BankFallbackCard({
    required this.amountToPay,
    required this.transferContent,
    required this.onCopyAccountNo,
  });

  final int amountToPay;
  final String transferContent;
  final VoidCallback onCopyAccountNo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.qr_code_2_rounded, size: 40, color: AppColors.brand),
          const SizedBox(height: 6),
          const Text(
            'Không tải được ảnh VietQR',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 10),
          _InfoLine(label: 'Ngân hàng', value: AppConstants.bankName),
          _InfoLine(label: 'STK', value: AppConstants.accountNo),
          _InfoLine(label: 'Chủ TK', value: AppConstants.accountName),
          _InfoLine(
            label: 'Số tiền',
            value: formatCurrency(amountToPay),
            valueColor: AppColors.brand,
            bold: true,
          ),
          _InfoLine(label: 'Nội dung CK', value: transferContent),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onCopyAccountNo,
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Sao chép STK'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferInfoCard extends StatelessWidget {
  const _TransferInfoCard({
    required this.amountToPay,
    required this.transferContent,
    required this.onCopyAccountNo,
    required this.onCopyAmount,
    required this.onCopyContent,
  });

  final int amountToPay;
  final String transferContent;
  final VoidCallback onCopyAccountNo;
  final VoidCallback onCopyAmount;
  final VoidCallback onCopyContent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Text(
              'Thông tin chuyển khoản',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _InfoLine(label: 'Ngân hàng', value: AppConstants.bankName),
          _InfoLine(label: 'Số tài khoản', value: AppConstants.accountNo),
          _InfoLine(label: 'Tên tài khoản', value: AppConstants.accountName),
          _InfoLine(
            label: 'Số tiền cần chuyển',
            value: formatVnd(amountToPay),
            valueColor: AppColors.brand,
            bold: true,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nội dung chuyển khoản',
                  style: TextStyle(color: AppColors.muted, fontSize: 11.5),
                ),
                const SizedBox(height: 2),
                Text(
                  transferContent,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onCopyAccountNo,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Sao chép STK'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onCopyAmount,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Sao chép số tiền'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              ElevatedButton.icon(
                onPressed: onCopyContent,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Sao chép nội dung CK'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? AppColors.ink,
                fontSize: bold ? 15 : 13.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissingAppointment extends StatelessWidget {
  const _MissingAppointment({required this.message, required this.onRetry});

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
            const Icon(Icons.receipt_long_outlined,
                size: 46, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
      ),
    );
  }
}
