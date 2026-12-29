import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/booking_repository.dart';
import '../booking/my_appointments_screen.dart';
import '../chat/chat_screen.dart';

class BookingConfirmationScreen extends StatelessWidget {
  const BookingConfirmationScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Xác nhận lịch hẹn')),
        body: StreamBuilder<AppointmentModel>(
          stream:
              context.read<BookingRepository>().watchAppointment(appointmentId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text('Không thể tải lịch hẹn: ${snapshot.error}'),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _BookingDetails(appointment: snapshot.data!);
          },
        ),
      );
}

class _BookingDetails extends StatefulWidget {
  const _BookingDetails({required this.appointment});

  final AppointmentModel appointment;

  @override
  State<_BookingDetails> createState() => _BookingDetailsState();
}

class _BookingDetailsState extends State<_BookingDetails> {
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    final isQuoteRequest = appointment.status == 'awaiting_quote';
    final isQuoteOffered = appointment.status == 'quote_offered';
    final isHolding = appointment.status == 'awaiting_confirmation';
    final expired = isHolding &&
        (appointment.expiresAt == null ||
            !appointment.expiresAt!.isAfter(DateTime.now()));
    final canSubmit = isHolding && !expired && !_isSubmitting;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Icon(
          appointment.status == 'pending'
              ? Icons.event_available
              : Icons.schedule,
          color: AppColors.gold,
          size: 56,
        ),
        const SizedBox(height: 12),
        Text(
          expired
              ? 'Đã hết thời gian giữ chỗ'
              : isQuoteRequest
                  ? 'Đã gửi yêu cầu nhuộm/tẩy'
                  : isQuoteOffered
                      ? 'Tiệm đã gửi báo giá'
                      : appointment.status == 'pending'
                          ? 'Đã gửi lịch, chờ tiệm xác nhận'
                          : 'Kiểm tra và xác nhận lịch',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 20),
        Card(
          color: AppColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(
                    label: 'Mã đặt lịch', value: appointment.bookingCode),
                _DetailRow(
                  label: isQuoteRequest || isQuoteOffered
                      ? 'Giờ mong muốn'
                      : 'Ngày và giờ',
                  value: isQuoteRequest || isQuoteOffered
                      ? '${appointment.date} · ${appointment.timeSlot} (tiệm xác nhận sau)'
                      : '${appointment.date} · ${appointment.timeSlot}–${appointment.endTime}',
                ),
                _DetailRow(label: 'Thợ', value: appointment.barberName),
                const Divider(height: 24),
                for (final item in appointment.items)
                  _DetailRow(
                    label: item['name'] as String? ?? 'Dịch vụ',
                    value: isQuoteRequest
                        ? 'Tiệm báo giá sau tư vấn'
                        : isQuoteOffered
                            ? 'Xem báo giá bên dưới'
                            : formatVnd(item['price'] as int? ?? 0),
                  ),
                if (isQuoteOffered) ...[
                  _DetailRow(
                    label: 'Báo giá',
                    value: formatVnd(appointment.quoteTotalPrice ?? 0),
                    emphasized: true,
                  ),
                  _DetailRow(
                    label: 'Thời lượng',
                    value: '${appointment.quoteDurationMinutes ?? 0} phút',
                  ),
                ] else if (!isQuoteRequest)
                  _DetailRow(
                    label: 'Thanh toán tại tiệm',
                    value: formatVnd(appointment.totalPrice),
                    emphasized: true,
                  ),
                if (appointment.customerNote.isNotEmpty)
                  _DetailRow(
                    label: 'Ghi chú tóc',
                    value: appointment.customerNote,
                  ),
                if (appointment.quoteNotes.isNotEmpty)
                  _DetailRow(
                    label: 'Tư vấn từ thợ',
                    value: appointment.quoteNotes,
                  ),
                if (isHolding && appointment.expiresAt != null)
                  _DetailRow(
                    label: 'Giữ khung giờ đến',
                    value: DateFormat('dd/MM/yyyy HH:mm')
                        .format(appointment.expiresAt!),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (isQuoteRequest || isQuoteOffered)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              isQuoteRequest
                  ? 'Yêu cầu chưa giữ khung giờ. Tiệm sẽ kiểm tra lịch, tư vấn và gửi báo giá trong chat.'
                  : 'Hãy xem báo giá trong mục Lịch hẹn. Chỉ khi bạn đồng ý, tiệm mới xác nhận và giữ khung giờ.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Không thu cọc, không cần chuyển khoản. Bạn thanh toán trực tiếp tại tiệm sau khi hoàn thành dịch vụ.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        const SizedBox(height: 12),
        if (isHolding)
          FilledButton(
            onPressed: canSubmit ? () => _confirm(context) : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.background,
              minimumSize: const Size.fromHeight(50),
            ),
            child: _isSubmitting
                ? const CircularProgressIndicator()
                : Text(expired ? 'Vui lòng đặt lại' : 'Xác nhận đặt lịch'),
          ),
        if (isQuoteRequest || isQuoteOffered) ...[
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const ChatSupportScreen(),
              ),
            ),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Mở chat với tiệm'),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const MyAppointmentsScreen(),
              ),
            ),
            icon: const Icon(Icons.event_outlined),
            label: Text(isQuoteOffered
                ? 'Xem báo giá và xác nhận'
                : 'Theo dõi yêu cầu trong Lịch hẹn'),
          ),
        ],
        if (isHolding)
          TextButton(
            onPressed: _isSubmitting ? null : () => _cancel(context),
            child: const Text('Hủy giữ khung giờ'),
          )
        else
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
      ],
    );
  }

  Future<void> _confirm(BuildContext context) async {
    setState(() => _isSubmitting = true);
    try {
      await context
          .read<BookingRepository>()
          .confirmBooking(widget.appointment.id);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy giữ khung giờ?'),
        content: const Text('Khung giờ sẽ được mở lại cho khách khác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lịch'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hủy lịch'),
          ),
        ],
      ),
    );
    if (shouldCancel != true || !context.mounted) return;
    setState(() => _isSubmitting = true);
    try {
      await context.read<BookingRepository>().cancelHold(widget.appointment.id);
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: emphasized ? AppColors.goldDark : AppColors.text,
                  fontWeight: emphasized ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      );
}
