import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/pricing_utils.dart';
import '../../core/utils/slot_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/barber_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/time_slot_model.dart';

/// Hộp thoại thêm / sửa lịch hẹn cho quản trị viên.
///
/// Trả về [AppointmentModel] đã được dựng (chưa lưu) khi bấm "Lưu", hoặc
/// `null` nếu huỷ.
class AppointmentFormDialog extends StatefulWidget {
  const AppointmentFormDialog({
    super.key,
    required this.services,
    required this.barbers,
    required this.timeSlots,
    this.appointment,
  });

  final List<ServiceModel> services;
  final List<BarberModel> barbers;
  final List<TimeSlotModel> timeSlots;
  final AppointmentModel? appointment;

  @override
  State<AppointmentFormDialog> createState() => _AppointmentFormDialogState();
}

class _AppointmentFormDialogState extends State<AppointmentFormDialog> {
  static const _statuses = <String, String>{
    'pending': 'Chờ xác nhận',
    'confirmed': 'Đã xác nhận',
    'completed': 'Hoàn thành',
    'cancelled': 'Đã huỷ',
    'no_show': 'Khách vắng',
  };

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final List<ServiceModel> _services;
  late final Set<String> _selectedServiceIds;
  late final List<BarberModel> _barbers;
  late final List<String> _times;
  late String _barberId;
  late String _time;
  late String _status;
  late String _paymentOption;
  late DateTime _date;
  String? _servicesError;

  @override
  void initState() {
    super.initState();
    final existing = widget.appointment;
    _nameController = TextEditingController(text: existing?.customerName ?? '');
    _phoneController =
        TextEditingController(text: existing?.customerPhone ?? '');
    _emailController =
        TextEditingController(text: existing?.customerEmail ?? '');
    _services = List.of(widget.services);
    final itemIds = <String>{
      for (final item in existing?.items ?? const <Map<String, dynamic>>[])
        if ((item['serviceId'] ?? '').toString().isNotEmpty)
          item['serviceId'].toString(),
    };
    if (itemIds.isEmpty && existing != null) {
      for (final item in existing.items) {
        final name = (item['name'] ?? '').toString();
        final match = _services.where((s) => s.name == name);
        if (match.isNotEmpty) itemIds.add(match.first.id);
      }
    }
    _selectedServiceIds = itemIds;
    _barbers = List.of(widget.barbers);
    if (existing != null &&
        existing.barberId.isNotEmpty &&
        !_barbers.any((b) => b.id == existing.barberId)) {
      _barbers.add(BarberModel(
        id: existing.barberId,
        name: existing.barberName.isEmpty
            ? existing.barberId
            : existing.barberName,
        specialty: '',
      ));
    }
    _barberId =
        existing?.barberId ?? (_barbers.isNotEmpty ? _barbers.first.id : '');
    _times = widget.timeSlots.map((slot) => slot.time).toList();
    final initialTime = existing?.timeSlot ?? '';
    if (initialTime.isNotEmpty && !_times.contains(initialTime)) {
      _times.add(initialTime);
    }
    _time = initialTime.isNotEmpty
        ? initialTime
        : (_times.isNotEmpty ? _times.first : '');
    _status = existing != null && _statuses.containsKey(existing.status)
        ? existing.status
        : 'pending';
    _paymentOption =
        existing?.paymentOption == 'deposit_30' ? 'deposit_30' : 'full';
    _date = DateTime.tryParse(existing?.date ?? '') ?? DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    final servicesValid = _selectedServiceIds.isNotEmpty;
    setState(() => _servicesError =
        servicesValid ? null : 'Vui lòng chọn ít nhất một dịch vụ.');
    if (!_formKey.currentState!.validate() || !servicesValid) return;

    final existing = widget.appointment;
    final chosen =
        _services.where((s) => _selectedServiceIds.contains(s.id)).toList();
    final items = chosen
        .map((s) => <String, dynamic>{
              'serviceId': s.id,
              'name': s.name,
              'price': s.price,
              'durationMinutes': s.durationMinutes,
            })
        .toList();
    final pricing = calculatePricing(chosen, paymentOption: _paymentOption);
    final totalPrice = pricing.totalPrice;
    final totalDuration = pricing.totalDurationMinutes;
    final paid = pricing.paidAmount;
    final remaining = pricing.remainingAmount;
    final barber = _barbers.firstWhere(
      (b) => b.id == _barberId,
      orElse: () => BarberModel(id: _barberId, name: _barberId, specialty: ''),
    );
    final dateKey = formatDateKey(_date);
    final endTime = _time.isEmpty
        ? existing?.endTime ?? ''
        : calculateEndTime(_time, totalDuration);
    final slotId = buildSlotId(
      date: dateKey,
      time: _time.isEmpty ? '00:00' : _time,
      barberId: _barberId,
    );
    final appointment = AppointmentModel(
      id: existing?.id ?? '',
      bookingCode: existing?.bookingCode ?? generateBookingCode(),
      userId: existing?.userId ?? '',
      customerName: _nameController.text.trim(),
      customerPhone: _phoneController.text.trim(),
      customerEmail: _emailController.text.trim(),
      barberId: _barberId,
      barberName: barber.name,
      items: items,
      totalPrice: totalPrice,
      totalDurationMinutes: totalDuration,
      paidAmount: existing != null && existing.status != 'awaiting_payment'
          ? existing.paidAmount
          : paid,
      remainingAmount: existing != null && existing.status != 'awaiting_payment'
          ? totalPrice - existing.paidAmount
          : remaining,
      date: dateKey,
      timeSlot: _time,
      endTime: endTime,
      slotIds: [slotId],
      paymentOption: _paymentOption,
      transferNote: existing?.transferNote ?? 'Lịch tạo bởi quản trị viên',
      status: _status,
      refundStatus: existing?.refundStatus ?? 'none',
      cancelReason: existing?.cancelReason,
      cancelledBy: existing?.cancelledBy,
      refundAmount: existing?.refundAmount ?? 0,
      revenueAmount: _status == 'completed' ? totalPrice : 0,
      createdAt: existing?.createdAt,
    );
    Navigator.of(context).pop(appointment);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.appointment;
    final isEdit = existing != null;
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: AppColors.canvas,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: screen.height - 48,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Sửa lịch hẹn ${existing.bookingCode}'
                          : 'Thêm lịch hẹn',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration:
                            const InputDecoration(labelText: 'Tên khách'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Vui lòng nhập tên khách.'
                                : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration:
                            const InputDecoration(labelText: 'Số điện thoại'),
                        validator: (value) {
                          final phone = (value ?? '').trim();
                          if (phone.isEmpty) {
                            return 'Vui lòng nhập số điện thoại.';
                          }
                          if (!RegExp(r'^0\d{8,10}$').hasMatch(phone)) {
                            return 'Số điện thoại phải bắt đầu bằng 0 và có 9-11 chữ số.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                            labelText: 'Email (không bắt buộc)'),
                        validator: (value) {
                          final email = (value ?? '').trim();
                          if (email.isEmpty) return null;
                          return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(email)
                              ? null
                              : 'Email không hợp lệ.';
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text('Dịch vụ',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      if (_services.isEmpty)
                        const Text(
                          'Chưa có dịch vụ nào trong bảng giá.',
                          style: TextStyle(color: AppColors.muted),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _services.map((service) {
                            final selected =
                                _selectedServiceIds.contains(service.id);
                            return FilterChip(
                              label: Text(
                                  '${service.name} · ${formatVnd(service.price)}'),
                              selected: selected,
                              selectedColor: AppColors.brand,
                              checkmarkColor: AppColors.onBrand,
                              labelStyle: TextStyle(
                                color: selected
                                    ? AppColors.onBrand
                                    : AppColors.ink,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                fontSize: 12.5,
                              ),
                              onSelected: (value) => setState(() {
                                if (value) {
                                  _selectedServiceIds.add(service.id);
                                } else {
                                  _selectedServiceIds.remove(service.id);
                                }
                                _servicesError = _selectedServiceIds.isEmpty
                                    ? 'Vui lòng chọn ít nhất một dịch vụ.'
                                    : null;
                              }),
                            );
                          }).toList(),
                        ),
                      if (_servicesError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _servicesError!,
                          style: const TextStyle(
                              color: AppColors.error, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue:
                                  _barberId.isEmpty ? null : _barberId,
                              isExpanded: true,
                              decoration:
                                  const InputDecoration(labelText: 'Thợ cắt'),
                              items: _barbers
                                  .map((barber) => DropdownMenuItem(
                                        value: barber.id,
                                        child: Text(barber.name,
                                            overflow: TextOverflow.ellipsis),
                                      ))
                                  .toList(),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                      ? 'Vui lòng chọn thợ.'
                                      : null,
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _barberId = value);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _time.isEmpty ? null : _time,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Giờ bắt đầu'),
                              items: _times
                                  .map((time) => DropdownMenuItem(
                                        value: time,
                                        child: Text(time),
                                      ))
                                  .toList(),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                      ? 'Vui lòng chọn giờ.'
                                      : null,
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _time = value);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(8),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Ngày hẹn',
                            prefixIcon: Icon(Icons.event_outlined, size: 20),
                          ),
                          child: Text(formatDate(_date)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _status,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Trạng thái'),
                              items: _statuses.entries
                                  .map((entry) => DropdownMenuItem(
                                        value: entry.key,
                                        child: Text(entry.value,
                                            overflow: TextOverflow.ellipsis),
                                      ))
                                  .toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _status = value);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _paymentOption,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Thanh toán'),
                              items: const [
                                DropdownMenuItem(
                                    value: 'full',
                                    child: Text('Chuyển đủ 100%')),
                                DropdownMenuItem(
                                    value: 'deposit_30',
                                    child: Text('Cọc 30%')),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _paymentOption = value);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Hủy'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submit,
                    child: Text(isEdit ? 'Lưu thay đổi' : 'Thêm lịch hẹn'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
