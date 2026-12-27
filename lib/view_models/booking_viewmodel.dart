import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../core/utils/pricing_utils.dart';
import '../core/utils/slot_utils.dart';
import '../data/models/appointment_model.dart';
import '../data/models/barber_model.dart';
import '../data/models/service_model.dart';
import '../data/models/shop_info_model.dart';
import '../data/models/slot_model.dart';
import '../data/models/user_model.dart';
import '../data/repositories/booking_repository.dart';
import '../data/repositories/salon_repository.dart';

class BookingViewModel extends ChangeNotifier {
  BookingViewModel({
    required BookingRepository bookingRepository,
    required SalonRepository salonRepository,
    required UserModel? user,
    String? preselectedServiceId,
  })  : _bookingRepository = bookingRepository,
        _salonRepository = salonRepository,
        _user = user,
        _preselectedServiceId = preselectedServiceId,
        customerName = user?.fullName ?? '',
        customerPhone = user?.phone ?? '';

  static const int maxAdvanceDays = 14;
  static const int minLeadMinutes = 60;
  static const int maxActiveAppointments = 2;
  static const _bookingCodeCharacters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  final BookingRepository _bookingRepository;
  final SalonRepository _salonRepository;
  final UserModel? _user;
  final String? _preselectedServiceId;
  final _random = Random.secure();

  List<ServiceModel> services = const [];
  List<BarberModel> barbers = const [];
  ShopInfoModel? shopInfo;
  List<SlotModel> slots = const [];
  final Set<String> selectedServiceIds = {};
  DateTime selectedDate = _dateOnly(DateTime.now());
  String? selectedBarberId;
  String? selectedTimeSlot;
  String customerName;
  String customerPhone;
  String customerNote = '';
  bool isLoading = false;
  bool isCreatingHold = false;
  String? error;

  StreamSubscription<List<SlotModel>>? _slotsSubscription;
  Timer? _availabilityTimer;

  List<ServiceModel> get selectedServices => services
      .where((service) => selectedServiceIds.contains(service.id))
      .toList(growable: false);
  bool get isQuoteRequest =>
      selectedServices.any((service) => service.requiresConsultation);

  int get totalPrice => calculateTotalPrice(selectedServices);
  int get totalDurationMinutes =>
      calculateTotalDurationMinutes(selectedServices);
  int get paidAmount => 0;
  int get remainingAmount => totalPrice;
  String get openTime => shopInfo?.openTime ?? '09:00';
  String get closeTime => shopInfo?.closeTime ?? '19:00';
  List<String> get timeSlots =>
      generateTimeSlots(openTime: openTime, closeTime: closeTime);

  List<String> get availableTimeSlots {
    final barberId = selectedBarberId;
    if (barberId == null || (totalDurationMinutes <= 0 && !isQuoteRequest)) {
      return const [];
    }

    final date = DateFormat('yyyy-MM-dd').format(selectedDate);
    final busySlotIds =
        slots.where((slot) => slot.isBusy).map((slot) => slot.id).toSet();
    return timeSlots
        .where((time) => isQuoteRequest
            ? _canSelectQuoteTime(time, barberId, date, busySlotIds)
            : _canSelectTime(
                time,
                barberId,
                date,
                busySlotIds,
              ))
        .toList(growable: false);
  }

  bool canSelectTime(String time) {
    final barberId = selectedBarberId;
    if (barberId == null || (totalDurationMinutes <= 0 && !isQuoteRequest)) {
      return false;
    }
    final date = DateFormat('yyyy-MM-dd').format(selectedDate);
    final busySlotIds =
        slots.where((slot) => slot.isBusy).map((slot) => slot.id).toSet();
    return isQuoteRequest
        ? _canSelectQuoteTime(time, barberId, date, busySlotIds)
        : _canSelectTime(time, barberId, date, busySlotIds);
  }

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _salonRepository.getServices(),
        _salonRepository.getBarbers(),
        _salonRepository.getShopInfo(),
      ]);
      services = (results[0] as List<ServiceModel>)
          .where((service) => service.isActive)
          .toList(growable: false);
      barbers = (results[1] as List<BarberModel>)
          .where((barber) => barber.isActive)
          .toList(growable: false);
      shopInfo = results[2] as ShopInfoModel;

      selectedServiceIds
        ..clear()
        ..addAll(
          services
              .where((service) => service.id == _preselectedServiceId)
              .map((service) => service.id),
        );
      selectedBarberId = barbers.isEmpty ? null : barbers.first.id;
      _subscribeToSlots();
      _availabilityTimer ??= Timer.periodic(
        const Duration(seconds: 30),
        (_) => notifyListeners(),
      );
    } catch (exception) {
      error = _messageFor(exception);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  bool isDateSelectable(DateTime date) {
    final selected = _dateOnly(date);
    final today = _dateOnly(DateTime.now());
    final lastBookableDay = today.add(const Duration(days: maxAdvanceDays));
    if (selected.isBefore(today) || selected.isAfter(lastBookableDay)) {
      return false;
    }
    return !(shopInfo?.closedDates.contains(
          DateFormat('yyyy-MM-dd').format(selected),
        ) ??
        false);
  }

  void setCustomerDetails(String name, String phone) {
    customerName = name.trim();
    customerPhone = phone.trim();
    notifyListeners();
  }

  void setCustomerNote(String note) {
    customerNote = note.trim();
    notifyListeners();
  }

  void toggleService(String serviceId, bool selected) {
    final matchingServices = services.where((item) => item.id == serviceId);
    if (matchingServices.isEmpty) return;
    final service = matchingServices.first;
    if (selected) {
      if (service.requiresConsultation) {
        selectedServiceIds.clear();
      } else {
        selectedServiceIds.removeWhere(
          (id) => services
              .any((item) => item.id == id && item.requiresConsultation),
        );
      }
      selectedServiceIds.add(serviceId);
    } else {
      selectedServiceIds.remove(serviceId);
    }
    selectedTimeSlot = null;
    error = null;
    notifyListeners();
  }

  void selectDate(DateTime date) {
    if (!isDateSelectable(date)) return;
    selectedDate = _dateOnly(date);
    selectedTimeSlot = null;
    error = null;
    _subscribeToSlots();
    notifyListeners();
  }

  void selectBarber(String barberId) {
    if (!barbers.any((barber) => barber.id == barberId)) return;
    selectedBarberId = barberId;
    selectedTimeSlot = null;
    error = null;
    _subscribeToSlots();
    notifyListeners();
  }

  void selectTime(String time) {
    if (!canSelectTime(time)) return;
    selectedTimeSlot = time;
    error = null;
    notifyListeners();
  }

  Future<String?> submitBooking() async {
    final validationError = _validateBooking();
    if (validationError != null) {
      error = validationError;
      notifyListeners();
      return null;
    }

    isCreatingHold = true;
    error = null;
    notifyListeners();
    try {
      final userId = _user!.uid;
      if (await _bookingRepository.countPending(userId) >=
          maxActiveAppointments) {
        throw StateError(
          'Bạn đã có tối đa 2 lịch/yêu cầu hoạt động (chờ báo giá, giữ chỗ, chờ xác nhận hoặc đã xác nhận). Vui lòng hủy hoặc đợi lịch hoàn tất.',
        );
      }

      final selectedSlot = selectedTimeSlot!;
      final date = DateFormat('yyyy-MM-dd').format(selectedDate);
      final bookingCode = _newBookingCode();
      final barber = barbers.firstWhere((item) => item.id == selectedBarberId);
      final quoteRequest = isQuoteRequest;
      final appointment = AppointmentModel(
        bookingCode: bookingCode,
        userId: userId,
        customerName: customerName.trim(),
        customerPhone: _normalizedPhone(customerPhone),
        barberId: barber.id,
        barberName: barber.name,
        items: selectedServices
            .map(
              (service) => {
                'serviceId': service.id,
                'name': service.name,
                'price': service.price,
                'durationMinutes': service.durationMinutes,
                'requiresConsultation': service.requiresConsultation,
              },
            )
            .toList(growable: false),
        totalPrice: quoteRequest ? 0 : totalPrice,
        totalDurationMinutes: quoteRequest ? 0 : totalDurationMinutes,
        paidAmount: 0,
        remainingAmount: quoteRequest ? 0 : remainingAmount,
        date: date,
        timeSlot: selectedSlot,
        endTime: quoteRequest
            ? selectedSlot
            : addMinutesToTime(selectedSlot, totalDurationMinutes),
        slotIds: quoteRequest
            ? const []
            : requiredSlotIds(
                date: date,
                startTime: selectedSlot,
                barberId: barber.id,
                durationMinutes: totalDurationMinutes,
                openTime: openTime,
                closeTime: closeTime,
              ),
        paymentOption: 'pay_at_shop',
        status: quoteRequest ? 'awaiting_quote' : 'awaiting_confirmation',
        customerNote: customerNote,
      );
      final appointmentId = quoteRequest
          ? await _bookingRepository.createQuoteRequest(appointment)
          : await _bookingRepository.createHold(appointment);
      return appointmentId;
    } catch (exception) {
      error = _messageFor(exception);
      if (exception is SlotTakenException) {
        _subscribeToSlots();
      }
      return null;
    } finally {
      isCreatingHold = false;
      notifyListeners();
    }
  }

  String? _validateBooking() {
    if (_user == null) return 'Vui lòng đăng nhập để đặt lịch.';
    if (customerName.trim().length < 2) {
      return 'Vui lòng nhập họ tên hợp lệ.';
    }
    if (!_isValidPhone(customerPhone)) {
      return 'Vui lòng nhập số điện thoại hợp lệ.';
    }
    if (selectedServiceIds.isEmpty ||
        (!isQuoteRequest && totalDurationMinutes <= 0)) {
      return 'Vui lòng chọn ít nhất một gói dịch vụ.';
    }
    if (isQuoteRequest && selectedServices.length > 1) {
      return 'Nhuộm/tẩy theo tư vấn cần gửi yêu cầu riêng, không ghép với dịch vụ khác.';
    }
    if (selectedBarberId == null) return 'Hiện chưa có thợ nhận lịch.';
    if (!isDateSelectable(selectedDate)) {
      return 'Ngày này không thể đặt lịch.';
    }
    if (selectedTimeSlot == null ||
        !availableTimeSlots.contains(selectedTimeSlot)) {
      return 'Vui lòng chọn khung giờ còn trống.';
    }
    return null;
  }

  bool _isValidPhone(String phone) {
    final normalized = phone.replaceAll(RegExp(r'[\s()-]'), '');
    return RegExp(r'^(?:\+84|0)\d{9,10}$').hasMatch(normalized);
  }

  String _normalizedPhone(String phone) =>
      phone.replaceAll(RegExp(r'[\s()-]'), '');

  String _newBookingCode() {
    final suffix = List.generate(
      6,
      (_) => _bookingCodeCharacters[_random.nextInt(
        _bookingCodeCharacters.length,
      )],
    ).join();
    return 'DL$suffix';
  }

  bool _canSelectTime(
    String time,
    String barberId,
    String date,
    Set<String> busySlotIds,
  ) =>
      canStartAt(
        date: date,
        startTime: time,
        barberId: barberId,
        durationMinutes: totalDurationMinutes,
        busySlotIds: busySlotIds,
        now: DateTime.now(),
        openTime: openTime,
        closeTime: closeTime,
        minLeadMinutes: minLeadMinutes,
      );

  bool _canSelectQuoteTime(
    String time,
    String barberId,
    String date,
    Set<String> busySlotIds,
  ) =>
      canStartAt(
        date: date,
        startTime: time,
        barberId: barberId,
        durationMinutes: bookingSlotMinutes,
        busySlotIds: busySlotIds,
        now: DateTime.now(),
        openTime: openTime,
        closeTime: closeTime,
        minLeadMinutes: minLeadMinutes,
      );

  void _subscribeToSlots() {
    _slotsSubscription?.cancel();
    final barberId = selectedBarberId;
    if (barberId == null) {
      slots = const [];
      return;
    }
    final date = DateFormat('yyyy-MM-dd').format(selectedDate);
    _slotsSubscription = _bookingRepository.watchSlots(date, barberId).listen(
      (updatedSlots) {
        slots = updatedSlots;
        if (selectedTimeSlot != null &&
            !availableTimeSlots.contains(selectedTimeSlot)) {
          selectedTimeSlot = null;
        }
        notifyListeners();
      },
      onError: (Object exception) {
        error = _messageFor(exception);
        notifyListeners();
      },
    );
  }

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _messageFor(Object exception) {
    if (exception is SlotTakenException) return exception.message;
    return exception.toString().replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    _slotsSubscription?.cancel();
    _availabilityTimer?.cancel();
    super.dispose();
  }
}
