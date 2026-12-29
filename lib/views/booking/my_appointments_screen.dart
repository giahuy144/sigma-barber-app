import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/my_appointments_viewmodel.dart';
import '../shared/public_layout.dart';

/// Màn hình "Lịch hẹn của tôi" (TV2).
class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  late final MyAppointmentsViewModel _viewModel;
  int _tab = 0;
  String? _watchedUid;
  String? _cancellingId;

  @override
  void initState() {
    super.initState();
    _viewModel = MyAppointmentsViewModel(context.read<AppointmentRepository>());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  bool _matches(AppointmentModel item) => switch (_tab) {
        0 => item.status == 'awaiting_payment' ||
            item.status == 'pending' ||
            item.status == 'confirmed',
        1 => item.status == 'completed',
        _ => item.status == 'cancelled' || item.status == 'no_show',
      };

  Future<void> _confirmCancel(AppointmentModel appointment) async {
    final now = DateTime.now();
    final appointmentTime =
        parseAppointmentDateTime(appointment.date, appointment.timeSlot) ?? now;
    final until = appointmentTime.difference(now);
    final withinFreeWindow =
        until >= const Duration(hours: AppConstants.freeCancelHours);
    final retained = calculateRetainedAmount(
      paidAmount: appointment.paidAmount,
      totalPrice: appointment.totalPrice,
      untilAppointment: until,
    );
    final refund = calculateRefundAmount(
      paidAmount: appointment.paidAmount,
      totalPrice: appointment.totalPrice,
      untilAppointment: until,
    );

    final timeText = until.isNegative
        ? 'Giờ hẹn đã qua.'
        : 'Còn ${until.inHours} giờ ${until.inMinutes % 60} phút trước giờ hẹn.';

    final String policyText;
    if (withinFreeWindow) {
      policyText = appointment.paidAmount > 0
          ? 'Bạn hủy trước ít nhất 2 giờ nên được hoàn 100% số tiền đã chuyển (${formatVnd(appointment.paidAmount)}).'
          : 'Bạn hủy trước ít nhất 2 giờ nên được hoàn 100% số tiền đã chuyển. Hiện đơn chưa thanh toán nên không phát sinh hoàn tiền.';
    } else if (appointment.paidAmount == 0) {
      policyText =
          'Bạn hủy trong vòng dưới 2 giờ trước giờ hẹn. Theo chính sách, tiệm giữ lại 30% giá trị đơn (${formatVnd((appointment.totalPrice * AppConstants.lateCancelRetentionRate).round())}). Đơn chưa thanh toán nên không phát sinh hoàn tiền.';
    } else {
      policyText =
          'Bạn hủy trong vòng dưới 2 giờ trước giờ hẹn. Theo chính sách, tiệm giữ lại 30% giá trị đơn (${formatVnd(retained)}) và hoàn lại ${formatVnd(refund)} trên tổng ${formatVnd(appointment.paidAmount)} đã thanh toán.';
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Hủy lịch ${appointment.bookingCode}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              timeText,
              style: TextStyle(
                color: withinFreeWindow ? AppColors.success : AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              policyText,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Giữ lịch'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onBrand,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xác nhận hủy'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancellingId = appointment.id);
    try {
      await _viewModel.cancel(appointment);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã hủy lịch ${appointment.bookingCode}.')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Không thể hủy lịch: ${exception.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final uid = auth.user?.uid;
    if (uid != _watchedUid) {
      _watchedUid = uid;
      if (uid != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _viewModel.watch(uid);
        });
      }
    }

    return PublicLayout(
      currentRoute: '/appointments',
      showFooter: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: AnimatedBuilder(
            animation: _viewModel,
            builder: (context, _) {
              if (auth.user == null) {
                return _LoginPrompt(
                  onLogin: () => Navigator.of(context).pushNamed('/login'),
                );
              }
              final items = _viewModel.appointments.where(_matches).toList();
              return RefreshIndicator(
                color: AppColors.brand,
                backgroundColor: AppColors.surface,
                onRefresh: () async {
                  if (uid != null) _viewModel.watch(uid);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ['Sắp tới', 'Hoàn thành', 'Đã hủy']
                          .asMap()
                          .entries
                          .map(
                            (entry) => ChoiceChip(
                              label: Text(entry.value),
                              selected: _tab == entry.key,
                              onSelected: (_) =>
                                  setState(() => _tab = entry.key),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                    if (_viewModel.isLoading)
                      const Padding(
                        padding: EdgeInsets.all(36),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_viewModel.error != null)
                      _MessageCard(
                        icon: Icons.error_outline_rounded,
                        title: 'Không thể tải lịch hẹn',
                        message: _viewModel.error!,
                        actionLabel: 'Thử lại',
                        onAction: () {
                          if (uid != null) _viewModel.watch(uid);
                        },
                      )
                    else if (items.isEmpty)
                      _MessageCard(
                        icon: Icons.event_busy_outlined,
                        title: 'Chưa có lịch hẹn',
                        message: _tab == 0
                            ? 'Bạn chưa có lịch hẹn sắp tới. Hãy đặt lịch để trải nghiệm dịch vụ tại Sigma Barber.'
                            : 'Không có lịch hẹn nào trong mục này.',
                      )
                    else
                      ...items.map(
                        (item) => _AppointmentCard(
                          appointment: item,
                          cancelling: _cancellingId == item.id,
                          onCancel: () => _confirmCancel(item),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Thẻ lịch hẹn
// ---------------------------------------------------------------------------

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.cancelling,
    required this.onCancel,
  });

  final AppointmentModel appointment;
  final bool cancelling;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final canPay = appointment.status == 'awaiting_payment';
    final canCancel =
        appointment.status == 'pending' || appointment.status == 'confirmed';
    final serviceNames = appointment.items
        .map((item) => item['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  appointment.bookingCode,
                  style: const TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              _StatusPill(status: appointment.status),
            ],
          ),
          const SizedBox(height: 10),
          if (serviceNames.isNotEmpty)
            Text(
              serviceNames,
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
              ),
            ),
          if (appointment.transferNote.trim().isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              appointment.transferNote.trim(),
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 8),
          _MetaRow(
            icon: Icons.calendar_today_outlined,
            text: '${appointment.timeSlot} · ${appointment.date}',
          ),
          const SizedBox(height: 4),
          _MetaRow(
            icon: Icons.person_outline_rounded,
            text: appointment.barberName,
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          _AmountRow(
              label: 'Tổng tiền', value: formatVnd(appointment.totalPrice)),
          _AmountRow(
            label: 'Đã thanh toán',
            value: formatVnd(appointment.paidAmount),
            valueColor: appointment.paidAmount > 0
                ? AppColors.success
                : AppColors.muted,
          ),
          _AmountRow(
            label: 'Còn lại thu tại tiệm',
            value: formatVnd(appointment.remainingAmount),
            valueColor: AppColors.brand,
            bold: true,
          ),
          if (appointment.status == 'confirmed') ...[
            const SizedBox(height: 12),
            _CheckInQr(bookingCode: appointment.bookingCode),
          ],
          if (canPay || canCancel) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canPay)
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pushNamed(
                      '/payment-qr',
                      arguments: appointment.id,
                    ),
                    icon: const Icon(Icons.qr_code_rounded, size: 17),
                    label: const Text('Thanh toán ngay'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                if (canCancel)
                  OutlinedButton.icon(
                    onPressed: cancelling ? null : onCancel,
                    icon: const Icon(Icons.event_busy_outlined, size: 17),
                    label: Text(cancelling ? 'Đang hủy...' : 'Hủy lịch'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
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

class _CheckInQr extends StatelessWidget {
  const _CheckInQr({required this.bookingCode});

  final String bookingCode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.sand,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.qr_code_2_rounded, color: AppColors.brand, size: 20),
              SizedBox(width: 6),
              Text(
                'Mã QR Check-in',
                style: TextStyle(
                  color: AppColors.brand,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: QrImageView(
              data: bookingCode,
              version: QrVersions.auto,
              size: 150,
              backgroundColor: Colors.white,
              semanticsLabel: 'Mã QR check-in $bookingCode',
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Xuất trình mã này tại tiệm để check-in nhanh.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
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
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: bold ? AppColors.ink : AppColors.muted,
                fontSize: 13,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? AppColors.ink,
              fontSize: bold ? 15 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Trạng thái lịch hẹn
// ---------------------------------------------------------------------------

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final meta = _statusMeta(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: meta.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: meta.color.withValues(alpha: 0.55)),
      ),
      child: Text(
        meta.label,
        style: TextStyle(
          color: meta.color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

({String label, Color color}) _statusMeta(String status) => switch (status) {
      'awaiting_payment' => (
          label: 'Chờ thanh toán',
          color: const Color(0xFFFFB74D),
        ),
      'pending' => (
          label: 'Chờ xác nhận',
          color: AppColors.brand,
        ),
      'confirmed' => (
          label: 'Đã xác nhận',
          color: const Color(0xFF64B5F6),
        ),
      'completed' => (
          label: 'Hoàn thành',
          color: AppColors.success,
        ),
      'cancelled' => (
          label: 'Đã hủy',
          color: AppColors.muted,
        ),
      'no_show' => (
          label: 'Khách vắng',
          color: AppColors.error,
        ),
      _ => (label: status, color: AppColors.muted),
    };

// ---------------------------------------------------------------------------
// Empty / error / login states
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
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.brand),
          const SizedBox(height: 12),
          Text(
            title,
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

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              size: 52,
              color: AppColors.brand,
            ),
            const SizedBox(height: 14),
            const Text(
              'Đăng nhập để xem lịch hẹn',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Xem và quản lý các lịch hẹn của bạn tại Sigma Barber.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton(onPressed: onLogin, child: const Text('Đăng nhập')),
          ],
        ),
      ),
    );
  }
}
