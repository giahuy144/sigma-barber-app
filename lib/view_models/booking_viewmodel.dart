import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/format_utils.dart';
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

/// ViewModel cho màn Đặt lịch (TV3).
///
/// Chỉ tạo giữ chỗ (`createHold`) rồi để màn Thanh toán QR xử lý phần xác
/// nhận chuyển khoản; tuyệt đối không tự gọi `confirmTransfer`.
class BookingViewModel extends ChangeNotifier {
  BookingViewModel(
    this._salon,
    this._booking, {
    this.preselectedServiceId,
  });

  final SalonRepository _salon;
  final BookingRepository _booking;

  /// Gói dịch vụ cần tick sẵn (khi mở từ Trang chủ).
  final String? preselectedServiceId;

  /// Số ngày tối đa được đặt trước (tính từ hôm nay).
  static const int maxAdvanceDays = 14;

  static const String _phonePattern = r'^0\d{9}$';

  StreamSubscription<List<SlotModel>>? _slotSubscription;
  Timer? _expiryTimer;

  List<ServiceModel> services = const [];
  List<BarberModel> barbers = const [];
  ShopInfoModel? shopInfo;
  List<SlotModel> occupiedSlots = const [];
  List<String> timeGrid = const [];

  final Set<String> selectedServiceIds = {};
  String? selectedBarberId;
  DateTime selectedDate = _today();
  String? selectedTime;

  /// `'full'` hoặc `'deposit_30'`; `null` nghĩa là khách chưa chọn.
  String? paymentOption;

  bool isLoading = false;
  bool isSubmitting = false;
  String? error;

  /// `true` nếu lần tạo giữ chỗ gần nhất thất bại vì trùng giờ.
  bool slotTaken = false;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  // ---------------------------------------------------------------------------
  // Getter dữ liệu
  // ---------------------------------------------------------------------------

  List<ServiceModel> get selectedServices => services
      .where((service) => selectedServiceIds.contains(service.id))
      .toList(growable: false);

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

  String get dateKey => formatDateKey(selectedDate);

  String get openTime => shopInfo?.openTime ?? kSlotOpenTime;

  String get closeTime => shopInfo?.closeTime ?? kSlotCloseTime;

  /// Số khung liên tiếp cần cho tổng thời lượng đã chọn.
  int get requiredSlots => requiredSlotCount(totalMinutes);

  /// Giờ kết thúc dự kiến (`HH:mm`) hoặc `null` nếu chưa chọn giờ.
  String? get endTime =>
      selectedTime == null ? null : calculateEndTime(selectedTime!, totalMinutes);

  /// Tập hợp các mốc giờ đang bận (held còn hạn / booked) của thợ đã chọn.
  Set<String> get busyTimes => occupiedSlots
      .where((slot) => slot.isBusy)
      .map((slot) => slot.timeSlot)
      .toSet();

  /// Breakdown tiền theo phương án đã chọn; nếu chưa chọn thì tạm tính `full`.
  PricingBreakdown get pricing => calculatePricing(
        selectedServices,
        paymentOption: paymentOption ?? kPaymentOptionFull,
      );

  /// Danh sách ngày được phép chọn: hôm nay → hôm nay + 14 ngày.
  List<DateTime> get selectableDates {
    final today = _today();
    return List.generate(
      maxAdvanceDays + 1,
      (index) => DateTime(today.year, today.month, today.day + index),
    );
  }

  // ---------------------------------------------------------------------------
  // Kiểm tra ngày / giờ
  // ---------------------------------------------------------------------------

  bool isDateClosed(DateTime date) =>
      shopInfo?.closedDates.contains(formatDateKey(date)) ?? false;

  bool isDateEnabled(DateTime date) {
    final today = _today();
    final day = DateTime(date.year, date.month, date.day);
    final diff = day.difference(today).inDays;
    return diff >= 0 && diff <= maxAdvanceDays && !isDateClosed(day);
  }

  /// Trạng thái khả dụng của ô [time] theo ngày, thợ và thời lượng đã chọn.
  SlotAvailability availabilityFor(String time, {DateTime? now}) {
    if (selectedBarberId == null) return SlotAvailability.busy;
    return checkSlotAvailability(
      time: time,
      date: selectedDate,
      durationMinutes: totalMinutes,
      busyTimes: busyTimes,
      closeTime: closeTime,
      now: now,
      grid: timeGrid,
    );
  }

  bool isTimeBusy(String time) => busyTimes.contains(time);

  bool isSlotSelectable(String time, {DateTime? now}) =>
      availabilityFor(time, now: now) == SlotAvailability.available;

  // ---------------------------------------------------------------------------
  // Tải dữ liệu
  // ---------------------------------------------------------------------------

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final data = await Future.wait([
        _salon.getServices(),
        _salon.getBarbers(),
        _salon.getShopInfo(),
      ]);
      services = data[0] as List<ServiceModel>;
      barbers = data[1] as List<BarberModel>;
      shopInfo = data[2] as ShopInfoModel;
      timeGrid = generateTimeSlots(
        openTime: openTime,
        closeTime: closeTime,
      );

      // Tick sẵn gói dịch vụ được truyền từ Trang chủ (nếu có trong danh sách).
      final preselected = preselectedServiceId;
      if (preselected != null &&
          services.any((service) => service.id == preselected)) {
        selectedServiceIds.add(preselected);
      }

      // Không tự động ép chọn thợ đầu tiên — khách phải tự chọn.
      if (!barbers.any((barber) => barber.id == selectedBarberId)) {
        selectedBarberId = null;
      }
      if (!isDateEnabled(selectedDate)) {
        selectedDate = _today();
      }
      _validateSelectedTime();
    } catch (exception) {
      error = _cleanError(exception);
    } finally {
      isLoading = false;
      _watchOccupiedSlots();
      notifyListeners();
    }
  }

  void _watchOccupiedSlots() {
    _slotSubscription?.cancel();
    _slotSubscription = null;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    final barberId = selectedBarberId;
    if (barberId == null) {
      occupiedSlots = const [];
      return;
    }
    _slotSubscription = _booking.watchSlots(dateKey, barberId).listen(
      (slots) {
        occupiedSlots = slots;
        _validateSelectedTime();
        _syncExpiryTimer();
        notifyListeners();
      },
      onError: (Object exception) {
        error = _cleanError(exception);
        notifyListeners();
      },
    );
  }

  /// Tải lại lưới giờ (dùng sau khi bị trùng giờ hoặc khi kéo làm mới).
  void refreshSlots() {
    _validateSelectedTime();
    _watchOccupiedSlots();
    notifyListeners();
  }

  void _syncExpiryTimer() {
    final hasExpiringHold = occupiedSlots.any((slot) =>
        slot.status == 'held' &&
        slot.expiresAt != null &&
        slot.expiresAt!.isAfter(DateTime.now()));
    if (hasExpiringHold) {
      _expiryTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (selectedTime != null && !isSlotSelectable(selectedTime!)) {
          selectedTime = null;
        }
        notifyListeners();
      });
    } else {
      _expiryTimer?.cancel();
      _expiryTimer = null;
    }
  }

  void _validateSelectedTime() {
    final time = selectedTime;
    if (time != null && !isSlotSelectable(time)) {
      selectedTime = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Thao tác chọn
  // ---------------------------------------------------------------------------

  void toggleService(String id) {
    if (!selectedServiceIds.add(id)) {
      selectedServiceIds.remove(id);
    }
    _validateSelectedTime();
    notifyListeners();
  }

  void selectBarber(String id) {
    if (!barbers.any((barber) => barber.id == id)) return;
    if (selectedBarberId == id) return;
    selectedBarberId = id;
    selectedTime = null;
    occupiedSlots = const [];
    _watchOccupiedSlots();
    notifyListeners();
  }

  void selectDate(DateTime date) {
    if (!isDateEnabled(date)) return;
    final day = DateTime(date.year, date.month, date.day);
    if (DateUtilsHelper.isSameDay(day, selectedDate)) return;
    selectedDate = day;
    selectedTime = null;
    occupiedSlots = const [];
    _watchOccupiedSlots();
    notifyListeners();
  }

  void selectTime(String time, {DateTime? now}) {
    if (!isSlotSelectable(time, now: now)) return;
    selectedTime = time;
    notifyListeners();
  }

  void selectPaymentOption(String option) {
    if (option != kPaymentOptionFull && option != kPaymentOptionDeposit30) {
      return;
    }
    paymentOption = option;
    notifyListeners();
  }

  void clearError() {
    if (error == null) return;
    error = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Tạo giữ chỗ
  // ---------------------------------------------------------------------------

  /// Kiểm tra dữ liệu và tạo giữ chỗ (`createHold`).
  ///
  /// Trả về `appointmentId` nếu thành công, `null` nếu thất bại (xem [error]
  /// và [slotTaken]).
  Future<String?> createHold({
    required UserModel? user,
    required String fullName,
    required String phone,
    String email = '',
    String note = '',
  }) async {
    if (isSubmitting) return null;
    final validationError = _validateDraft(fullName, phone);
    if (validationError != null) {
      error = validationError;
      slotTaken = false;
      notifyListeners();
      return null;
    }

    final barber = selectedBarber!;
    final startTime = selectedTime!;
    final option = paymentOption!;
    final breakdown =
        calculatePricing(selectedServices, paymentOption: option);
    final occupiedTimes = occupiedStartTimes(startTime, totalMinutes);
    final end = calculateEndTime(startTime, totalMinutes);

    final draft = AppointmentModel(
      bookingCode: generateBookingCode(),
      userId: user?.uid ?? 'guest',
      customerName: fullName.trim(),
      customerPhone: phone.trim(),
      customerEmail: email.trim(),
      barberId: barber.id,
      barberName: barber.name,
      items: selectedServices
          .map((service) => <String, dynamic>{
                'serviceId': service.id,
                'name': service.name,
                'price': service.price,
                'durationMinutes': service.durationMinutes,
              })
          .toList(),
      totalPrice: breakdown.totalPrice,
      totalDurationMinutes: breakdown.totalDurationMinutes,
      paidAmount: breakdown.paidAmount,
      remainingAmount: breakdown.remainingAmount,
      date: dateKey,
      timeSlot: startTime,
      endTime: end,
      slotIds: occupiedTimes
          .map((time) => buildSlotId(
                date: dateKey,
                time: time,
                barberId: barber.id,
              ))
          .toList(),
      paymentOption: option,
      transferNote: note.trim(),
      expiresAt:
          DateTime.now().add(const Duration(minutes: AppConstants.holdMinutes)),
    );

    isSubmitting = true;
    error = null;
    slotTaken = false;
    notifyListeners();
    try {
      return await _booking.createHold(draft);
    } on SlotTakenException {
      slotTaken = true;
      error = 'Khung giờ vừa có người giữ. Vui lòng chọn giờ khác.';
      selectedTime = null;
      _watchOccupiedSlots();
      return null;
    } catch (exception) {
      error = _cleanError(exception);
      return null;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  String? _validateDraft(String fullName, String phone) {
    if (selectedServices.isEmpty) {
      return 'Vui lòng chọn ít nhất một gói dịch vụ.';
    }
    if (selectedBarber == null) {
      return 'Vui lòng chọn thợ cắt.';
    }
    if (!isDateEnabled(selectedDate)) {
      return 'Ngày đã chọn không khả dụng. Vui lòng chọn ngày khác.';
    }
    if (selectedTime == null) {
      return 'Vui lòng chọn khung giờ.';
    }
    if (paymentOption == null) {
      return 'Vui lòng chọn phương án thanh toán.';
    }
    if (fullName.trim().isEmpty) {
      return 'Vui lòng nhập họ tên.';
    }
    if (!RegExp(_phonePattern).hasMatch(phone.trim())) {
      return 'Số điện thoại không hợp lệ (10 số, bắt đầu bằng 0).';
    }
    if (!isSlotSelectable(selectedTime!)) {
      return 'Khung giờ vừa có người giữ. Vui lòng chọn giờ khác.';
    }
    return null;
  }

  String _cleanError(Object exception) =>
      exception.toString().replaceFirst('Exception: ', '');

  @override
  void dispose() {
    _slotSubscription?.cancel();
    _expiryTimer?.cancel();
    super.dispose();
  }
}

/// So sánh ngày theo năm/tháng/ngày mà không cần import Flutter material.
class DateUtilsHelper {
  DateUtilsHelper._();

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
