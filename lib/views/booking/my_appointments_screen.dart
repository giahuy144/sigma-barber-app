import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/time_slot_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/my_appointments_viewmodel.dart';
import '../shared/public_layout.dart';

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});
  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  late final MyAppointmentsViewModel _viewModel;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _viewModel = MyAppointmentsViewModel(context.read<AppointmentRepository>());
    final user = context.read<AuthViewModel>().user;
    if (user != null) _viewModel.watch(user.uid);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  bool _matches(AppointmentModel item) => switch (_tab) {
        0 => item.status == 'confirmed' ||
            item.status == 'pending' ||
            item.status == 'awaiting_payment',
        1 => item.status == 'completed',
        _ => item.status == 'cancelled' || item.status == 'no_show',
      };

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = context.watch<AuthViewModel>();
    return PublicLayout(
      currentRoute: '/appointments',
      child: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) => ListView(children: [
          SiteContent(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionHeading(
                eyebrow:
                    'TÀI KHOẢN  /  ${auth.user?.fullName.toUpperCase() ?? strings.t('navAccount').toUpperCase()}',
                title: strings.t('appointmentsTitle'),
              ),
              const SizedBox(height: 22),
              Wrap(
                  spacing: 8,
                  children: [
                    strings.t('upcoming'),
                    strings.t('completed'),
                    strings.t('cancelled')
                  ]
                      .asMap()
                      .entries
                      .map((entry) => ChoiceChip(
                            label: Text(entry.value),
                            selected: _tab == entry.key,
                            onSelected: (_) => setState(() => _tab = entry.key),
                          ))
                      .toList()),
              const SizedBox(height: 20),
              if (auth.user == null)
                _LoginNotice(strings: strings)
              else if (_viewModel.isLoading)
                const Center(
                    child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator()))
              else if (_viewModel.error != null)
                _MessageCard(message: strings.t('errorGeneric'))
              else
                _appointmentList(
                    _viewModel.appointments.where(_matches).toList(), strings),
              if (auth.user != null) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strings.t('appointmentHelpTitle'),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 5),
                        Text(strings.t('appointmentHelpBody'),
                            style: const TextStyle(color: AppColors.muted)),
                      ]),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _appointmentList(List<AppointmentModel> items, AppStrings strings) {
    if (items.isEmpty)
      return _MessageCard(message: strings.t('emptyAppointments'));
    return LayoutBuilder(builder: (context, constraints) {
      final cols = constraints.maxWidth > 850 ? 2 : 1;
      return GridView.count(
        crossAxisCount: cols,
        childAspectRatio: cols == 1 ? 1.35 : 1.95,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: items
            .map((item) => _AppointmentCard(
                  appointment: item,
                  onCancel: () => _cancel(item),
                  onReschedule: () => _reschedule(item),
                ))
            .toList(),
      );
    });
  }

  Future<void> _cancel(AppointmentModel appointment) async {
    final strings = AppStrings.of(context);
    final confirmed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => CancelAppointmentScreen(appointment: appointment),
    ));
    if (confirmed == true) {
      await _viewModel.cancel(appointment);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.t('cancelled'))),
        );
    }
  }

  Future<void> _reschedule(AppointmentModel appointment) async {
    final slots = await context.read<SalonRepository>().getTimeSlots();
    if (!mounted) return;
    final result =
        await Navigator.of(context).push<(String, String)>(MaterialPageRoute(
      builder: (_) =>
          RescheduleAppointmentScreen(appointment: appointment, slots: slots),
    ));
    if (result != null) {
      await _viewModel.reschedule(appointment, result.$1, result.$2);
    }
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard(
      {required this.appointment,
      required this.onCancel,
      required this.onReschedule});
  final AppointmentModel appointment;
  final VoidCallback onCancel;
  final VoidCallback onReschedule;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final active =
        appointment.status == 'pending' || appointment.status == 'confirmed';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(
                  strings.t('bookingCode', {'code': appointment.bookingCode}),
                  style: const TextStyle(
                      color: AppColors.brand, fontWeight: FontWeight.w700))),
          _StatusPill(status: appointment.status),
        ]),
        const SizedBox(height: 11),
        Wrap(
            spacing: 6,
            runSpacing: 3,
            children: appointment.items
                .map((item) => Text(
                      item['name']?.toString() ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ))
                .toList()),
        const SizedBox(height: 8),
        Text('${appointment.timeSlot} · ${appointment.date}',
            style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 3),
        Text(appointment.barberName,
            style: const TextStyle(color: AppColors.muted)),
        const Spacer(),
        Row(children: [
          Expanded(
              child: Text(strings.t('payAtSalon'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(color: AppColors.muted, fontSize: 12))),
          MoneyText(appointment.totalPrice),
        ]),
        if (active) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: onReschedule, child: Text(strings.t('reschedule'))),
            TextButton(
                onPressed: onCancel, child: Text(strings.t('cancelBooking'))),
          ]),
        ],
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final title = status == 'completed'
        ? strings.t('completed')
        : status == 'cancelled' || status == 'no_show'
            ? strings.t('cancelled')
            : strings.t('confirmed');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: AppColors.sand, borderRadius: BorderRadius.circular(24)),
      child: Text(title,
          style: const TextStyle(
              color: AppColors.brand,
              fontSize: 12,
              fontWeight: FontWeight.w600)),
    );
  }
}

class CancelAppointmentScreen extends StatelessWidget {
  const CancelAppointmentScreen({super.key, required this.appointment});
  final AppointmentModel appointment;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      showFooter: false,
      child: SiteContent(
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionHeading(title: strings.t('cancelBooking')),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                  color: AppColors.soft,
                  borderRadius: BorderRadius.circular(12)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        strings.t('cancelQuestion',
                            {'code': appointment.bookingCode}),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 17)),
                    const SizedBox(height: 12),
                    Text('${appointment.timeSlot} · ${appointment.date}'),
                    const SizedBox(height: 10),
                    Text(strings.t('cancelBody'),
                        style: const TextStyle(color: AppColors.muted)),
                  ]),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(strings.t('cancel'))),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(context, true),
                child: Text(strings.t('confirmCancel')),
              ),
            ]),
          ]),
        )),
      ),
    );
  }
}

class RescheduleAppointmentScreen extends StatefulWidget {
  const RescheduleAppointmentScreen(
      {super.key, required this.appointment, required this.slots});
  final AppointmentModel appointment;
  final List<TimeSlotModel> slots;
  @override
  State<RescheduleAppointmentScreen> createState() =>
      _RescheduleAppointmentScreenState();
}

class _RescheduleAppointmentScreenState
    extends State<RescheduleAppointmentScreen> {
  late DateTime _date;
  String? _time;
  @override
  void initState() {
    super.initState();
    final initial =
        DateTime.tryParse(widget.appointment.date) ?? DateTime.now();
    _date = initial.add(const Duration(days: 1));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      showFooter: false,
      child: ListView(children: [
        SiteContent(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeading(title: strings.t('reschedule')),
          const SizedBox(height: 20),
          Text(strings.t('newTime'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(14, (index) {
                final day = DateTime.now().add(Duration(days: index + 1));
                return ChoiceChip(
                  label: Text(DateFormat('EEE d/M', 'vi').format(day)),
                  selected: DateUtils.isSameDay(_date, day),
                  onSelected: (_) => setState(() {
                    _date = day;
                    _time = null;
                  }),
                );
              })),
          const SizedBox(height: 22),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.slots
                  .map((slot) => ChoiceChip(
                        label: Text(slot.time),
                        selected: _time == slot.time,
                        onSelected: (_) => setState(() => _time = slot.time),
                      ))
                  .toList()),
          const SizedBox(height: 24),
          Align(
              alignment: Alignment.centerRight,
              child: PrimaryAction(
                label: strings.t('saveChanges'),
                onPressed: _time == null
                    ? null
                    : () => Navigator.pop(context,
                        (DateFormat('yyyy-MM-dd').format(_date), _time!)),
                icon: Icons.check_rounded,
              )),
        ])),
      ]),
    );
  }
}

class _LoginNotice extends StatelessWidget {
  const _LoginNotice({required this.strings});
  final AppStrings strings;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(children: [
            const Icon(Icons.calendar_month_outlined,
                size: 38, color: AppColors.brand),
            const SizedBox(height: 12),
            Text(strings.t('loginBody'), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ElevatedButton(
                onPressed: () => Navigator.of(context).pushNamed('/login'),
                child: Text(strings.t('navLogin'))),
          ]),
        ),
      );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
            color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
        child: Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted)),
      );
}
