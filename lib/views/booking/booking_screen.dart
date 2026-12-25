import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_tokens.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/barber_model.dart';
import '../../data/repositories/booking_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../../view_models/booking_viewmodel.dart';
import '../shared/public_layout.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});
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
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _viewModel = BookingViewModel(
      context.read<SalonRepository>(),
      context.read<BookingRepository>(),
    );
    final user = context.read<AuthViewModel>().user;
    _name.text = user?.fullName ?? '';
    _phone.text = user?.phone ?? '';
    _email.text = user?.email ?? '';
    _viewModel.load();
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

  void _next() {
    final strings = AppStrings.of(context);
    final message = switch (_step) {
      0 when _viewModel.selectedServices.isEmpty =>
        strings.t('selectServiceHint'),
      1 when _viewModel.selectedBarber == null => strings.t('selectBarberHint'),
      2 when _viewModel.selectedTime == null => strings.t('selectSlotHint'),
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (_step == 3) {
      _submit();
    } else {
      setState(() => _step++);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final id = await _viewModel.submit(
      user: auth.user,
      fullName: _name.text,
      phone: _phone.text,
      email: _email.text,
      note: _note.text,
    );
    if (!mounted) return;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                _viewModel.error ?? AppStrings.of(context).t('errorGeneric'))),
      );
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => BookingSuccessScreen(appointmentId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      currentRoute: '/booking',
      showFooter: false,
      child: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          if (_viewModel.isLoading && _viewModel.services.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_viewModel.error != null && _viewModel.services.isEmpty) {
            return Center(child: Text(strings.t('errorGeneric')));
          }
          return Column(
            children: [
              SiteContent(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.t('bookingEyebrow', {'step': '${_step + 1}'}),
                        style: const TextStyle(
                            color: AppColors.brand,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            fontSize: 11)),
                    const SizedBox(height: 14),
                    Row(
                      children: List.generate(
                          4,
                          (index) => Expanded(
                                child: Container(
                                  height: 3,
                                  margin: EdgeInsets.only(
                                      right: index == 3 ? 0 : 6),
                                  decoration: BoxDecoration(
                                    color: index <= _step
                                        ? AppColors.brand
                                        : AppColors.line,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              )),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          strings.t('stepServices'),
                          strings.t('stepBarber'),
                          strings.t('stepDate'),
                          strings.t('stepDetails'),
                        ]
                            .asMap()
                            .entries
                            .map((entry) => Text(entry.value,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: entry.key == _step
                                      ? AppColors.brand
                                      : AppColors.muted,
                                  fontWeight: entry.key == _step
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                )))
                            .toList()),
                  ],
                ),
              ),
              Expanded(
                child: SiteContent(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: _stepContent(strings),
                ),
              ),
              _bookingAction(strings),
            ],
          );
        },
      ),
    );
  }

  Widget _stepContent(AppStrings strings) =>
      LayoutBuilder(builder: (context, constraints) {
        final wide =
            MediaQuery.sizeOf(context).width >= AppTokens.mobileBreakpoint;
        final content = switch (_step) {
          0 => _servicesStep(strings),
          1 => _barberStep(strings),
          2 => _dateStep(strings),
          _ => _detailsStep(strings),
        };
        if (_step == 3 && wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: content),
            const SizedBox(width: 48),
            SizedBox(width: 340, child: _summary(strings)),
          ]);
        }
        return content;
      });

  Widget _servicesStep(AppStrings strings) => ListView(
        children: [
          SectionHeading(
              title: strings.t('chooseServices'),
              body: strings.t('chooseServicesBody')),
          const SizedBox(height: 20),
          ..._viewModel.services.map((service) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ServiceTile(
                  name: service.name,
                  minutes: service.durationMinutes,
                  price: service.price,
                  imagePath: service.imageUrl,
                  onTap: () => _viewModel.toggleService(service.id),
                  trailing: Checkbox(
                    value: _viewModel.selectedServiceIds.contains(service.id),
                    onChanged: (_) => _viewModel.toggleService(service.id),
                  ),
                ),
              )),
        ],
      );

  Widget _barberStep(AppStrings strings) => ListView(
        children: [
          SectionHeading(
              title: strings.t('chooseBarber'),
              body: strings.t('chooseBarberBody')),
          const SizedBox(height: 20),
          ..._viewModel.barbers.map((barber) => _BarberChoice(
                barber: barber,
                selected: barber.id == _viewModel.selectedBarberId,
                onTap: () => _viewModel.selectBarber(barber.id),
              )),
          const SizedBox(height: 8),
          Text(strings.t('barberTip'),
              style: const TextStyle(color: AppColors.muted)),
        ],
      );

  Widget _dateStep(AppStrings strings) {
    final today = DateTime.now();
    final days = List.generate(
        21, (i) => DateTime(today.year, today.month, today.day + i + 1));
    final month = DateFormat.yMMMM('vi').format(_viewModel.selectedDate);
    final morning =
        _viewModel.timeSlots.where((slot) => slot.period == 'morning').toList();
    final afternoon = _viewModel.timeSlots
        .where((slot) => slot.period == 'afternoon')
        .toList();
    return ListView(children: [
      SectionHeading(
          title: strings.t('chooseDateTime'),
          body: strings.t('chooseDateBody')),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.cardRadius),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(month,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 14),
          SizedBox(
            height: 78,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final day = days[index];
                final selected =
                    DateUtils.isSameDay(day, _viewModel.selectedDate);
                return InkWell(
                  onTap: () => _viewModel.selectDate(day),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 54,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.brand : AppColors.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(DateFormat('EE', 'vi').format(day),
                              style: TextStyle(
                                  color:
                                      selected ? Colors.white : AppColors.muted,
                                  fontSize: 11)),
                          const SizedBox(height: 4),
                          Text('${day.day}',
                              style: TextStyle(
                                  color:
                                      selected ? Colors.white : AppColors.ink,
                                  fontWeight: FontWeight.w700)),
                        ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          _timeGroup(strings.t('morning'), morning),
          const SizedBox(height: 18),
          _timeGroup(strings.t('afternoon'), afternoon),
        ]),
      ),
    ]);
  }

  Widget _timeGroup(String title, List<dynamic> slots) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: slots.map((slot) {
                final time = slot.time as String;
                final busy = _viewModel.isTimeBusy(time);
                return ChoiceChip(
                  label: Text(time),
                  selected: !busy && _viewModel.selectedTime == time,
                  onSelected: busy ? null : (_) => _viewModel.selectTime(time),
                );
              }).toList()),
        ],
      );

  Widget _detailsStep(AppStrings strings) => Form(
        key: _formKey,
        child: ListView(
          children: [
            SectionHeading(
                title: strings.t('contactDetails'),
                body: strings.t('contactDetailsBody')),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: strings.t('fullName')),
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? strings.t('required')
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: strings.t('phone')),
              validator: (value) =>
                  RegExp(r'^0\d{9}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : strings.t('invalidPhone'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration:
                  InputDecoration(labelText: strings.t('emailOptional')),
              validator: (value) =>
                  value == null || value.isEmpty || value.contains('@')
                      ? null
                      : strings.t('invalidEmail'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(
                  labelText: strings.t('noteOptional'),
                  hintText: strings.t('noteHint')),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: AppColors.soft,
                  borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.brand),
                const SizedBox(width: 10),
                Expanded(child: Text(strings.t('payAtSalon'))),
              ]),
            ),
            if (MediaQuery.sizeOf(context).width <
                AppTokens.mobileBreakpoint) ...[
              const SizedBox(height: 24),
              _summary(strings),
            ],
          ],
        ),
      );

  Widget _summary(AppStrings strings) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(strings.t('bookingSummary'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ..._viewModel.selectedServices.map((service) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text(service.name)),
                  MoneyText(service.price),
                ]),
              )),
          const Divider(height: 22),
          Row(children: [
            Expanded(
                child: Text(strings.t('total'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            MoneyText(_viewModel.totalPrice, emphasized: true),
          ]),
        ]),
      );

  Widget _bookingAction(AppStrings strings) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SiteContent(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Row(children: [
            if (_step > 0)
              OutlinedButton.icon(
                onPressed: () => setState(() => _step--),
                icon: const Icon(Icons.arrow_back_rounded),
                label: Text(strings.t('back')),
              ),
            const Spacer(),
            if (_step < 3) ...[
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(
                    strings.t('durationMinutes',
                        {'minutes': _viewModel.totalMinutes}),
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12)),
                MoneyText(_viewModel.totalPrice),
              ]),
              const SizedBox(width: 18),
            ],
            PrimaryAction(
              label: _step == 3
                  ? strings.t('confirmBooking')
                  : strings.t('continue'),
              onPressed: _viewModel.isSubmitting ? null : _next,
              icon: _viewModel.isSubmitting
                  ? Icons.hourglass_top
                  : Icons.arrow_forward_rounded,
            ),
          ]),
        ),
      );
}

class _BarberChoice extends StatelessWidget {
  const _BarberChoice(
      {required this.barber, required this.selected, required this.onTap});
  final BarberModel barber;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? AppColors.sand : Colors.white,
              border: Border.all(
                  color: selected ? AppColors.brand : AppColors.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Image.asset(barber.avatarUrl,
                    width: 52, height: 52, fit: BoxFit.cover),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(barber.name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(barber.specialty,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 13)),
                  ])),
              Text('★ ${barber.rating.toStringAsFixed(1)}',
                  style: const TextStyle(
                      color: AppColors.brand, fontWeight: FontWeight.w600)),
              const SizedBox(width: 12),
              Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: AppColors.brand),
            ]),
          ),
        ),
      );
}

class BookingSuccessScreen extends StatelessWidget {
  const BookingSuccessScreen({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      showFooter: true,
      child: FutureBuilder<AppointmentModel>(
        future: context
            .read<BookingRepository>()
            .watchAppointment(appointmentId)
            .first,
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final appointment = snapshot.data!;
          return ListView(children: [
            SiteContent(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                          color: AppColors.sand, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded,
                          color: AppColors.brand, size: 34),
                    ),
                    const SizedBox(height: 20),
                    Text(strings.t('bookingSuccess'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(strings.t('bookingSuccessBody'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 26),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.line)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                strings.t('bookingCode',
                                    {'code': appointment.bookingCode}),
                                style: const TextStyle(
                                    color: AppColors.brand,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6)),
                            const SizedBox(height: 14),
                            Text(
                                '${appointment.timeSlot} · ${appointment.date}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Text(appointment.barberName),
                            const SizedBox(height: 12),
                            ...appointment.items.map((item) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Text(item['name']?.toString() ?? ''),
                                )),
                            const Divider(height: 26),
                            Row(children: [
                              Expanded(
                                  child: Text(strings.t('total'),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))),
                              MoneyText(appointment.totalPrice,
                                  emphasized: true),
                            ]),
                          ]),
                    ),
                    const SizedBox(height: 22),
                    PrimaryAction(
                      label: strings.t('appointmentsTitle'),
                      icon: Icons.calendar_month_outlined,
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/appointments'),
                    ),
                  ]),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
