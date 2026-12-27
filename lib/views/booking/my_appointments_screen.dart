import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/pricing_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/my_appointments_viewmodel.dart';
import '../chat/chat_screen.dart';

class MyAppointmentsScreen extends StatelessWidget {
  const MyAppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthViewModel>().user?.uid;
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('Vui lòng đăng nhập để xem lịch hẹn')),
      );
    }
    return ChangeNotifierProvider(
      create: (context) => MyAppointmentsViewModel(
        repository: context.read<AppointmentRepository>(),
        uid: uid,
      )..load(),
      child: const _MyAppointmentsContent(),
    );
  }
}

class _MyAppointmentsContent extends StatelessWidget {
  const _MyAppointmentsContent();

  @override
  Widget build(BuildContext context) => Consumer<MyAppointmentsViewModel>(
        builder: (context, model, _) => Scaffold(
          appBar: AppBar(title: const Text('Lịch hẹn của tôi')),
          body: model.isLoading
              ? const Center(child: CircularProgressIndicator())
              : model.appointments.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.event_available,
                              size: 64, color: AppColors.gold),
                          SizedBox(height: 12),
                          Text('Bạn chưa có lịch hẹn',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: model.appointments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final appointment = model.appointments[index];
                        return _AppointmentCard(
                          appointment: appointment,
                          onCancel: () => _cancel(context, model, appointment),
                          onAcceptQuote: () =>
                              _acceptQuote(context, appointment),
                          onOpenChat: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const ChatSupportScreen(),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      );

  Future<void> _cancel(
    BuildContext context,
    MyAppointmentsViewModel model,
    AppointmentModel appointment,
  ) async {
    final isQuoteRequest = appointment.status == 'awaiting_quote' ||
        appointment.status == 'quote_offered';
    if (!isQuoteRequest &&
        !parseAppointmentStart(appointment.date, appointment.timeSlot)
            .isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể hủy lịch sau khi giờ hẹn đã bắt đầu.'),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          appointment.status == 'quote_offered'
              ? 'Từ chối báo giá?'
              : 'Xác nhận hủy lịch',
        ),
        content: const Text(
          'Yêu cầu sẽ được hủy. Không thu phí và không có khung giờ nào bị giữ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              appointment.status == 'quote_offered'
                  ? 'Từ chối báo giá'
                  : 'Xác nhận hủy',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final success = await model.cancel(appointment);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? 'Đã hủy yêu cầu/lịch hẹn.'
            : model.error ?? 'Không thể hủy lịch'),
      ),
    );
  }

  Future<void> _acceptQuote(
    BuildContext context,
    AppointmentModel appointment,
  ) async {
    try {
      final shop = await context.read<SalonRepository>().getShopInfo();
      await context.read<BookingRepository>().acceptDyeQuote(
            appointment.id,
            openTime: shop.openTime,
            closeTime: shop.closeTime,
          );
      if (!context.mounted) return;
      final customer = context.read<AuthViewModel>().user;
      if (customer != null) {
        try {
          await context.read<ChatRepository>().sendCustomerMessage(
                customerId: customer.uid,
                customerName: customer.fullName,
                text:
                    'Mình đồng ý báo giá ${formatVnd(appointment.quoteTotalPrice ?? 0)} '
                    'cho lịch ${appointment.bookingCode}. Lịch đã được xác nhận.',
              );
        } catch (error) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Lịch đã xác nhận nhưng không gửi được tin nhắn thông báo: $error',
              ),
            ),
          );
          return;
        }
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã xác nhận lịch nhuộm/tẩy. Bạn thanh toán tại tiệm.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.onCancel,
    required this.onAcceptQuote,
    required this.onOpenChat,
  });

  final AppointmentModel appointment;
  final VoidCallback onCancel;
  final VoidCallback onAcceptQuote;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final isQuoteRequest = appointment.status == 'awaiting_quote';
    final isQuoteOffered = appointment.status == 'quote_offered';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    appointment.bookingCode,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                _StatusChip(status: appointment.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isQuoteRequest || isQuoteOffered
                  ? '${appointment.date} · giờ mong muốn ${appointment.timeSlot}'
                  : '${appointment.date} · ${appointment.timeSlot}–${appointment.endTime}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Thợ: ${appointment.barberName}',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!isQuoteRequest)
                  _AmountChip(
                    label: isQuoteOffered
                        ? 'Báo giá (chưa thanh toán)'
                        : 'Thanh toán tại tiệm',
                    value: formatVnd(
                      isQuoteOffered
                          ? appointment.quoteTotalPrice ?? 0
                          : appointment.totalPrice,
                    ),
                  ),
                if (isQuoteOffered)
                  _AmountChip(
                    label: 'Thời lượng dự kiến',
                    value: '${appointment.quoteDurationMinutes} phút',
                  ),
              ],
            ),
            if (appointment.customerNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Tình trạng tóc: ${appointment.customerNote}',
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ],
            if (isQuoteOffered) ...[
              const SizedBox(height: 8),
              Text(
                '${appointment.quoteBleachPasses ?? 0} lần tẩy'
                '${appointment.quoteNotes.isEmpty ? '' : ' · ${appointment.quoteNotes}'}',
                style: const TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onAcceptQuote,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Đồng ý báo giá & xác nhận lịch'),
              ),
              OutlinedButton(
                onPressed: onCancel,
                child: const Text('Từ chối báo giá'),
              ),
            ] else if (isQuoteRequest) ...[
              const SizedBox(height: 8),
              const Text(
                'Giờ chưa được giữ. Tiệm sẽ báo giá và xác nhận thời lượng trong chat.',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onOpenChat,
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Mở chat với tiệm'),
              ),
            ],
            if (appointment.status == 'confirmed') ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      color: Colors.white,
                      child: QrImageView(
                        data: appointment.bookingCode,
                        size: 150,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Đưa mã QR này cho Admin khi check-in',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
            if (appointment.status == 'awaiting_quote' ||
                appointment.status == 'awaiting_confirmation' ||
                appointment.status == 'pending' ||
                appointment.status == 'confirmed') ...[
              if (parseAppointmentStart(
                appointment.date,
                appointment.timeSlot,
              ).isAfter(DateTime.now())) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Hủy lịch'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'awaiting_quote' => 'Chờ tiệm báo giá',
      'quote_offered' => 'Chờ bạn duyệt báo giá',
      'awaiting_confirmation' => 'Đang giữ chỗ',
      'pending' => 'Chờ xác nhận',
      'confirmed' => 'Đã xác nhận',
      'completed' => 'Hoàn thành',
      'cancelled' => 'Đã hủy',
      'expired' => 'Hết hạn giữ chỗ',
      'no_show' => 'Khách vắng',
      _ => status,
    };
    return Chip(
      label: Text(label),
      backgroundColor: AppColors.surfaceSoft,
      side: BorderSide.none,
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('$label: $value'),
      );
}
