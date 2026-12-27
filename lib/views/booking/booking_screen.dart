import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/booking_viewmodel.dart';
import '../chat/chat_screen.dart';
import 'booking_confirmation_screen.dart';

class BookingScreen extends StatelessWidget {
  const BookingScreen({super.key, this.preselectedServiceId});

  final String? preselectedServiceId;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) => BookingViewModel(
          bookingRepository: context.read<BookingRepository>(),
          salonRepository: context.read<SalonRepository>(),
          user: context.read<AuthViewModel>().user,
          preselectedServiceId: preselectedServiceId,
        )..load(),
        child: const _BookingForm(),
      );
}

class _BookingForm extends StatelessWidget {
  const _BookingForm();

  @override
  Widget build(BuildContext context) => Consumer<BookingViewModel>(
        builder: (context, model, _) => Scaffold(
          appBar: AppBar(title: const Text('Đặt lịch dịch vụ')),
          body: model.isLoading
              ? const Center(child: CircularProgressIndicator())
              : SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      if (model.error != null) ...[
                        _ErrorBanner(message: model.error!),
                        const SizedBox(height: 16),
                      ],
                      _SectionHeading(
                        title: 'Thông tin khách hàng',
                        icon: Icons.person_outline,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: model.customerName,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Họ và tên',
                          prefixIcon: Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => model.setCustomerDetails(
                            value, model.customerPhone),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: model.customerPhone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) =>
                            model.setCustomerDetails(model.customerName, value),
                      ),
                      const SizedBox(height: 24),
                      _SectionHeading(
                        title: 'Ngày và thợ cắt',
                        icon: Icons.calendar_month_outlined,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _chooseDate(context, model),
                              icon: const Icon(Icons.calendar_today),
                              label: Text(
                                DateFormat('dd/MM/yyyy')
                                    .format(model.selectedDate),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (model.barbers.isEmpty)
                        const _EmptyHint('Hiện chưa có thợ nhận đặt lịch.')
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: model.barbers
                              .map(
                                (barber) => ChoiceChip(
                                  label: Text(barber.name),
                                  selected: model.selectedBarberId == barber.id,
                                  onSelected: (_) =>
                                      model.selectBarber(barber.id),
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 24),
                      _SectionHeading(
                        title: 'Chọn dịch vụ',
                        icon: Icons.content_cut,
                      ),
                      const SizedBox(height: 8),
                      if (model.services.isEmpty)
                        const _EmptyHint('Chưa có gói dịch vụ đang mở.')
                      else
                        ...model.services.map(
                          (service) => _ServiceTile(
                            service: service,
                            selected:
                                model.selectedServiceIds.contains(service.id),
                            onChanged: (selected) =>
                                model.toggleService(service.id, selected),
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (model.isQuoteRequest) ...[
                        const _EmptyHint(
                          'Gửi yêu cầu nhuộm/tẩy trước. Thợ sẽ tư vấn, báo giá và thời lượng; khung giờ chỉ được xác nhận sau khi bạn đồng ý.',
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: model.customerNote,
                          minLines: 2,
                          maxLines: 4,
                          maxLength: 500,
                          decoration: const InputDecoration(
                            labelText: 'Mô tả tình trạng tóc / màu mong muốn',
                            hintText:
                                'Ví dụ: tóc đã nhuộm đen, muốn lên màu nâu lạnh...',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: model.setCustomerNote,
                        ),
                        const SizedBox(height: 12),
                      ],
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ChatSupportScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Cần tư vấn nhuộm/tẩy? Chat với thợ'),
                      ),
                      const SizedBox(height: 24),
                      _SectionHeading(
                        title: model.isQuoteRequest
                            ? 'Giờ bạn mong muốn'
                            : 'Khung giờ còn trống',
                        icon: Icons.schedule,
                      ),
                      const SizedBox(height: 8),
                      if (model.isQuoteRequest)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Đây là giờ đề xuất, chưa được giữ. Tiệm sẽ kiểm tra thời lượng thực tế và xác nhận sau.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      if (model.totalDurationMinutes == 0 &&
                          !model.isQuoteRequest)
                        const _EmptyHint(
                          'Chọn gói dịch vụ để xem khung giờ phù hợp.',
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (model.availableTimeSlots.isEmpty) ...[
                              const _EmptyHint(
                                'Ngày này không còn khung giờ phù hợp. Hãy chọn ngày hoặc thợ khác.',
                              ),
                              const SizedBox(height: 8),
                            ],
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: model.timeSlots.map((time) {
                                final canSelect = model.canSelectTime(time);
                                return ChoiceChip(
                                  label: Text(time),
                                  selected: model.selectedTimeSlot == time,
                                  onSelected: canSelect
                                      ? (_) => model.selectTime(time)
                                      : null,
                                  disabledColor: AppColors.surface,
                                  labelStyle: TextStyle(
                                    color: canSelect
                                        ? AppColors.text
                                        : AppColors.textMuted,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      const SizedBox(height: 24),
                      _SummaryCard(model: model),
                      const SizedBox(height: 20),
                      Text(
                        model.isQuoteRequest
                            ? 'Chưa thu cọc hoặc thanh toán. Bạn sẽ xem giá và thời lượng trước khi đồng ý xác nhận lịch.'
                            : 'Không thu cọc và không thanh toán online. Bạn thanh toán tại tiệm sau khi sử dụng dịch vụ.',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: model.isCreatingHold ||
                                model.isLoading ||
                                model.services.isEmpty
                            ? null
                            : () => _submitBooking(context, model),
                        icon: model.isCreatingHold
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(model.isQuoteRequest
                                ? Icons.send_outlined
                                : Icons.lock_clock),
                        label: Text(
                          model.isCreatingHold
                              ? 'Đang gửi yêu cầu...'
                              : model.isQuoteRequest
                                  ? 'Gửi yêu cầu nhuộm/tẩy'
                                  : 'Tiếp tục xác nhận lịch',
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          backgroundColor: AppColors.gold,
                          foregroundColor: AppColors.background,
                        ),
                      ),
                      if (!model.isQuoteRequest) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Khung giờ tạm giữ 10 phút trong lúc bạn xác nhận lịch.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      );

  Future<void> _chooseDate(BuildContext context, BookingViewModel model) async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: model.selectedDate,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year, today.month, today.day + 14),
      selectableDayPredicate: model.isDateSelectable,
      helpText: 'Chọn ngày đặt lịch',
    );
    if (date != null) model.selectDate(date);
  }

  Future<void> _submitBooking(
    BuildContext context,
    BookingViewModel model,
  ) async {
    final appointmentId = await model.submitBooking();
    if (!context.mounted || appointmentId == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingConfirmationScreen(appointmentId: appointmentId),
      ),
    );
  }
}

String _formatVnd(int amount) =>
    '${NumberFormat.decimalPattern('vi_VN').format(amount)} ₫';

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ],
      );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.service,
    required this.selected,
    required this.onChanged,
  });

  final ServiceModel service;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: CheckboxListTile(
          value: selected,
          onChanged: (value) => onChanged(value ?? false),
          title: Text(service.name),
          subtitle: Text(
            service.requiresConsultation
                ? 'Thợ xác nhận giá sau khi xem yêu cầu'
                : _formatVnd(service.price),
          ),
          activeColor: AppColors.gold,
          controlAffinity: ListTileControlAffinity.leading,
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.model});

  final BookingViewModel model;

  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.surface,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _SummaryRow(
                label: 'Thời lượng',
                value: model.isQuoteRequest
                    ? 'Tiệm xác nhận sau'
                    : model.totalDurationMinutes == 0
                        ? 'Chưa chọn'
                        : '${model.totalDurationMinutes} phút',
              ),
              const Divider(height: 20),
              _SummaryRow(
                label: 'Tổng thanh toán tại tiệm',
                value: model.isQuoteRequest
                    ? 'Báo giá sau tư vấn'
                    : _formatVnd(model.totalPrice),
                emphasized: true,
              ),
            ],
          ),
        ),
      );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: emphasized ? AppColors.gold : AppColors.text,
            ),
          ),
        ],
      );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child:
            Text(message, style: const TextStyle(color: AppColors.textMuted)),
      );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.error.withAlpha(30),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child:
                  Text(message, style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      );
}
