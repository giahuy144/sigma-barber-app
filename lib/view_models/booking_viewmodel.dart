import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../data/models/appointment_model.dart';
import '../data/models/barber_model.dart';
import '../data/models/service_model.dart';
import '../data/models/slot_model.dart';
import '../data/models/time_slot_model.dart';
import '../data/models/user_model.dart';
import '../data/repositories/booking_repository.dart';
import '../data/repositories/salon_repository.dart';

class BookingViewModel extends ChangeNotifier {
  BookingViewModel(this._salon, this._booking);

  final SalonRepository _salon;
  final BookingRepository _booking;
  StreamSubscription<List<SlotModel>>? _slotSubscription;
  List<ServiceModel> services = const [];
  List<BarberModel> barbers = const [];
  List<TimeSlotModel> timeSlots = const [];
  List<SlotModel> occupiedSlots = const [];
  final Set<String> selectedServiceIds = {};
  String? selectedBarberId;
  DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
  String? selectedTime;
  bool isLoading = false;
  bool isSubmitting = false;
  String? error;

  List<ServiceModel> get selectedServices => services
      .where((service) => selectedServiceIds.contains(service.id))
      .toList();
  int get totalPrice =>
      selectedServices.fold(0, (sum, item) => sum + item.price);
  int get totalMinutes =>
      selectedServices.fold(0, (sum, item) => sum + item.durationMinutes);
  BarberModel? get selectedBarber {
    for (final barber in barbers) {
      if (barber.id == selectedBarberId) return barber;
    }
    return null;
  }

  String get dateKey => DateFormat('yyyy-MM-dd').format(selectedDate);

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final data = await Future.wait([
        _salon.getServices(),
        _salon.getBarbers(),
        _salon.getTimeSlots(),
      ]);
      services = data[0] as List<ServiceModel>;
      barbers = data[1] as List<BarberModel>;
      timeSlots = data[2] as List<TimeSlotModel>;
      if (barbers.isNotEmpty) selectedBarberId ??= barbers.first.id;
      _watchOccupiedSlots();
    } catch (exception) {
      error = exception.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void _watchOccupiedSlots() {
    final barberId = selectedBarberId;
    if (barberId == null) return;
    _slotSubscription?.cancel();
    _slotSubscription = _booking.watchSlots(dateKey, barberId).listen((slots) {
      occupiedSlots = slots;
      notifyListeners();
    }, onError: (Object exception) {
      error = exception.toString();
      notifyListeners();
    });
  }

  void toggleService(String id) {
    if (!selectedServiceIds.add(id)) selectedServiceIds.remove(id);
    notifyListeners();
  }

  void selectBarber(String id) {
    selectedBarberId = id;
    selectedTime = null;
    _watchOccupiedSlots();
    notifyListeners();
  }

  void selectDate(DateTime date) {
    selectedDate = DateTime(date.year, date.month, date.day);
    selectedTime = null;
    _watchOccupiedSlots();
    notifyListeners();
  }

  void selectTime(String time) {
    if (isTimeBusy(time)) return;
    selectedTime = time;
    notifyListeners();
  }

  bool isTimeBusy(String time) =>
      occupiedSlots.any((slot) => slot.timeSlot == time && slot.isBusy);

  Future<String?> submit({
    required UserModel? user,
    required String fullName,
    required String phone,
    required String email,
    required String note,
  }) async {
    if (selectedServices.isEmpty ||
        selectedBarber == null ||
        selectedTime == null) {
      error = 'booking_required_selection';
      notifyListeners();
      return null;
    }
    isSubmitting = true;
    error = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final code = 'NP${DateFormat('MMddHHmm').format(now)}';
      final barber = selectedBarber!;
      final slotId =
          '${barber.id}_${dateKey}_${selectedTime!.replaceAll(':', '')}';
      final appointment = AppointmentModel(
        bookingCode: code,
        userId: user?.uid ?? 'guest',
        customerName: fullName.trim(),
        customerPhone: phone.trim(),
        customerEmail: email.trim(),
        barberId: barber.id,
        barberName: barber.name,
        items: selectedServices
            .map((service) => {
                  'serviceId': service.id,
                  'name': service.name,
                  'price': service.price,
                  'durationMinutes': service.durationMinutes,
                })
            .toList(),
        totalPrice: totalPrice,
        totalDurationMinutes: totalMinutes,
        paidAmount: 0,
        remainingAmount: totalPrice,
        date: dateKey,
        timeSlot: selectedTime!,
        endTime: selectedTime!,
        slotIds: [slotId],
        paymentOption: 'at_salon',
        transferNote: note.trim(),
      );
      final appointmentId = await _booking.createHold(appointment);
      await _booking.confirmTransfer(appointmentId);
      return appointmentId;
    } catch (exception) {
      error = exception.toString();
      return null;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _slotSubscription?.cancel();
    super.dispose();
  }
}
