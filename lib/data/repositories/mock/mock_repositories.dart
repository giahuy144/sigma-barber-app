// TODO (TV1): Bản giả lập 4 Repository để làm song song Tuần 1.
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/appointment_policy.dart';
import '../../../core/utils/slot_utils.dart';
import '../../../core/utils/web_storage.dart';

import '../../models/appointment_model.dart';
import '../../models/barber_model.dart';
import '../../models/chat_message_model.dart';
import '../../models/hairstyle_model.dart';
import '../../models/product_model.dart';
import '../../models/service_model.dart';
import '../../models/shop_info_model.dart';
import '../../models/slot_model.dart';
import '../../models/user_model.dart';
import '../../models/time_slot_model.dart';
import '../appointment_repository.dart';
import '../auth_repository.dart';
import '../booking_repository.dart';
import '../chat_repository.dart';
import '../salon_repository.dart';

/// Kho dữ liệu giả dùng chung, để đơn do TV3 tạo hiện ra ở màn của TV2 và TV4.
/// Dữ liệu mất khi tắt app.
class MockStore {
  final appointments = <String, AppointmentModel>{};
  final slots = <String, SlotModel>{};
  final chatMessages = <String, List<ChatMessageModel>>{};
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  String newId() => 'mock${_nextId++}';
  void notify() => _changes.add(null);

  Stream<T> watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  void update(String id, AppointmentModel Function(AppointmentModel) change) {
    appointments[id] = change(appointments[id]!);
    notify();
  }

  void releaseSlots(String appointmentId) =>
      slots.removeWhere((_, s) => s.appointmentId == appointmentId);
}

/// Tài khoản thử: khach@test.com / admin@test.com, mật khẩu 123456.
class MockAuthRepository implements AuthRepository {
  final _users = <String, UserModel>{
    'khach@test.com': const UserModel(
        uid: 'u1',
        fullName: 'Khách Thử',
        phone: '0901234567',
        email: 'khach@test.com'),
    'admin@test.com': const UserModel(
        uid: 'admin',
        fullName: 'Quản Trị',
        phone: '0907654321',
        email: 'admin@test.com'),
  };
  final _passwords = <String, String>{
    'khach@test.com': '123456',
    'admin@test.com': '123456'
  };
  UserModel? _current;

  @override
  Future<UserModel?> getCurrentUser() async => _current;

  @override
  Future<UserModel> signIn(String email, String password) async {
    final normalized = email.trim().toLowerCase();
    UserModel? account;
    for (final user in _users.values) {
      if (user.email.toLowerCase() == normalized || user.phone == normalized) {
        account = user;
        break;
      }
    }
    if (account == null || _passwords[account.email] != password)
      throw Exception('Sai email hoặc mật khẩu');
    return _current = account;
  }

  @override
  Future<UserModel> register(
      String fullName, String phone, String email, String password) async {
    if (_users.containsKey(email)) throw Exception('Email đã được sử dụng');
    final user = UserModel(
        uid: 'u${_users.length + 1}',
        fullName: fullName,
        phone: phone,
        email: email);
    _users[email] = user;
    _passwords[email] = password;
    return _current = user;
  }

  @override
  Future<bool> isAdmin(String uid) async => uid == 'admin';

  @override
  Future<void> updateProfile(String fullName, String phone) async {
    final u = _current!;
    _current = _users[u.email] =
        UserModel(uid: u.uid, fullName: fullName, phone: phone, email: u.email);
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => _current = null;
}

class MockSalonRepository extends SalonRepository {
  List<ServiceModel>? _services;
  List<ProductModel>? _products;
  List<BarberModel>? _barbers;
  List<HairstyleModel>? _hairstyles;
  List<TimeSlotModel>? _timeSlots;
  ShopInfoModel? _shopInfo;
  List<String>? _homeImages;

  Future<void> _load() async {
    if (_services != null) return;
    final serviceJson =
        jsonDecode(await rootBundle.loadString('assets/data/services.json'))
            as List;
    final productJson =
        jsonDecode(await rootBundle.loadString('assets/data/products.json'))
            as List;
    final barberJson =
        jsonDecode(await rootBundle.loadString('assets/data/barbers.json'))
            as List;
    final styleJson =
        jsonDecode(await rootBundle.loadString('assets/data/hairstyles.json'))
            as List;
    final slotJson =
        jsonDecode(await rootBundle.loadString('assets/data/time_slots.json'))
            as List;
    final shopJson =
        jsonDecode(await rootBundle.loadString('assets/data/shop_info.json'))
            as Map;
    _services = serviceJson
        .map((item) => ServiceModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _products = productJson
        .map((item) => ProductModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _barbers = barberJson
        .map((item) => BarberModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    final rawStyles = readLocalStorage('sigma_hairstyles');
    if (rawStyles != null && rawStyles.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawStyles) as List;
        _hairstyles = decoded
            .map((item) => HairstyleModel.fromMap(
                item['id'] as String, Map<String, dynamic>.from(item as Map)))
            .toList();
      } catch (_) {}
    }
    _hairstyles ??= styleJson
        .map((item) => HairstyleModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _timeSlots = slotJson
        .map((item) =>
            TimeSlotModel.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
    _shopInfo = ShopInfoModel.fromMap(Map<String, dynamic>.from(shopJson));
    final rawHome = readLocalStorage('sigma_home_images');
    if (rawHome != null && rawHome.isNotEmpty) {
      try {
        _homeImages = List<String>.from(jsonDecode(rawHome) as List);
        final first = _homeImages!.isNotEmpty ? _homeImages!.first : '';
        _shopInfo = ShopInfoModel(
          name: _shopInfo!.name,
          address: _shopInfo!.address,
          hotline: _shopInfo!.hotline,
          openTime: _shopInfo!.openTime,
          closeTime: _shopInfo!.closeTime,
          closedDates: _shopInfo!.closedDates,
          heroImageUrl: first,
        );
      } catch (_) {}
    }
  }

  @override
  Future<List<ServiceModel>> getServices() async {
    await _load();
    return _services!.where((service) => service.isActive).toList();
  }

  @override
  Future<List<ServiceModel>> getAllServices() async {
    await _load();
    return List.unmodifiable(_services!);
  }

  @override
  Future<void> saveService(ServiceModel service) async {
    await _load();
    final index = _services!.indexWhere((item) => item.id == service.id);
    if (index < 0) {
      _services!.add(service);
    } else {
      _services![index] = service;
    }
    notifyListeners();
  }

  @override
  Future<void> deleteService(String id) async {
    await _load();
    _services!.removeWhere((service) => service.id == id);
    notifyListeners();
  }

  @override
  Future<List<ProductModel>> getProducts() async {
    await _load();
    return _products!.where((product) => product.isActive).toList();
  }

  @override
  Future<List<ProductModel>> getAllProducts() async {
    await _load();
    return List.unmodifiable(_products!);
  }

  @override
  Future<void> saveProduct(ProductModel product) async {
    await _load();
    final index = _products!.indexWhere((item) => item.id == product.id);
    if (index < 0) {
      _products!.add(product);
    } else {
      _products![index] = product;
    }
    notifyListeners();
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _load();
    _products!.removeWhere((product) => product.id == id);
    notifyListeners();
  }

  @override
  Future<List<HairstyleModel>> getHairstyles() async {
    await _load();
    return List.unmodifiable(_hairstyles!);
  }

  @override
  Future<void> saveHairstyle(HairstyleModel hairstyle) async {
    await _load();
    final index = _hairstyles!.indexWhere((item) => item.id == hairstyle.id);
    if (index >= 0) {
      _hairstyles![index] = hairstyle;
    } else {
      _hairstyles!.add(hairstyle);
    }
    writeLocalStorage(
      'sigma_hairstyles',
      jsonEncode(_hairstyles!.map((e) => {'id': e.id, ...e.toMap()}).toList()),
    );
    notifyListeners();
  }

  @override
  Future<void> deleteHairstyle(String id) async {
    await _load();
    _hairstyles!.removeWhere((item) => item.id == id);
    writeLocalStorage(
      'sigma_hairstyles',
      jsonEncode(_hairstyles!.map((e) => {'id': e.id, ...e.toMap()}).toList()),
    );
    notifyListeners();
  }

  @override
  Future<List<BarberModel>> getBarbers() async {
    await _load();
    return _barbers!.where((barber) => barber.isActive).toList();
  }

  @override
  Future<List<BarberModel>> getAllBarbers() async {
    await _load();
    return List.unmodifiable(_barbers!);
  }

  @override
  Future<void> saveBarber(BarberModel barber) async {
    await _load();
    final index = _barbers!.indexWhere((item) => item.id == barber.id);
    if (index >= 0) {
      _barbers![index] = barber;
    } else {
      _barbers!.add(barber);
    }
    notifyListeners();
  }

  @override
  Future<void> deleteBarber(String id) async {
    await _load();
    _barbers!.removeWhere((barber) => barber.id == id);
    notifyListeners();
  }

  @override
  Future<ShopInfoModel> getShopInfo() async {
    await _load();
    return _shopInfo!;
  }

  @override
  Future<List<String>> getHomeImages() async {
    await _load();
    if (_homeImages == null) {
      final raw = readLocalStorage('sigma_home_images');
      if (raw != null && raw.isNotEmpty) {
        try {
          _homeImages = List<String>.from(jsonDecode(raw) as List);
        } catch (_) {}
      }
      _homeImages ??= [
        if (_shopInfo!.heroImageUrl.isNotEmpty) _shopInfo!.heroImageUrl,
      ];
    }
    return List.unmodifiable(_homeImages!);
  }

  @override
  Future<void> saveHomeImages(List<String> images) async {
    await _load();
    _homeImages = List<String>.from(images);
    writeLocalStorage('sigma_home_images', jsonEncode(_homeImages));
    final first = _homeImages!.isNotEmpty ? _homeImages!.first : '';
    _shopInfo = ShopInfoModel(
      name: _shopInfo!.name,
      address: _shopInfo!.address,
      hotline: _shopInfo!.hotline,
      openTime: _shopInfo!.openTime,
      closeTime: _shopInfo!.closeTime,
      closedDates: _shopInfo!.closedDates,
      heroImageUrl: first,
    );
    notifyListeners();
  }

  @override
  Future<List<TimeSlotModel>> getTimeSlots() async {
    await _load();
    return List.unmodifiable(_timeSlots!);
  }
}

class MockBookingRepository implements BookingRepository {
  MockBookingRepository(this.store);
  final MockStore store;

  @override
  Stream<List<SlotModel>> watchSlots(String date, String barberId) =>
      store.watch(() => store.slots.values
          .where((s) => s.date == date && s.barberId == barberId)
          .toList());

  @override
  Future<String> createHold(AppointmentModel draft) async {
    if (draft.slotIds.any((id) => store.slots[id]?.isBusy ?? false))
      throw SlotTakenException();
    final id = store.newId();
    final expiresAt = DateTime.now().add(const Duration(minutes: 10));
    store.appointments[id] = draft.copyWith(
        id: id, status: 'awaiting_payment', expiresAt: expiresAt);
    final slotTimes = draft.totalDurationMinutes > 0
        ? occupiedStartTimes(draft.timeSlot, draft.totalDurationMinutes)
        : [draft.timeSlot];
    for (var i = 0; i < draft.slotIds.length; i++) {
      final slotId = draft.slotIds[i];
      store.slots[slotId] = SlotModel(
        id: slotId,
        date: draft.date,
        timeSlot: i < slotTimes.length ? slotTimes[i] : draft.timeSlot,
        barberId: draft.barberId,
        appointmentId: id,
        userId: draft.userId,
        status: 'held',
        expiresAt: expiresAt,
      );
    }
    store.notify();
    return id;
  }

  @override
  Future<String> createQuoteRequest(AppointmentModel draft) async {
    if (draft.status != 'awaiting_quote' ||
        draft.slotIds.isNotEmpty ||
        draft.items.length != 1) {
      throw ArgumentError('Yêu cầu nhuộm/tẩy không hợp lệ.');
    }
    final id = store.newId();
    store.appointments[id] = draft.copyWith(id: id);
    store.notify();
    return id;
  }

  @override
  Future<void> confirmBooking(String appointmentId) async {
    final current = store.appointments[appointmentId];
    if (current == null) {
      throw StateError('Không tìm thấy lịch hẹn.');
    }
    if (current.status == 'pending') return;
    if (current.status != 'awaiting_confirmation' &&
        current.status != 'awaiting_payment') {
      throw StateError('Lịch hẹn không còn ở trạng thái đang giữ chỗ.');
    }
    if (current.expiresAt == null ||
        !current.expiresAt!.isAfter(DateTime.now())) {
      store.releaseSlots(appointmentId);
      store.update(appointmentId, (a) => a.copyWith(status: 'expired'));
      throw StateError('Đã hết 10 phút giữ chỗ. Vui lòng đặt lại khung giờ.');
    }
    await confirmTransfer(appointmentId);
  }

  @override
  Future<void> acceptDyeQuote(
    String appointmentId, {
    required String openTime,
    required String closeTime,
  }) async {
    final appointment = store.appointments[appointmentId];
    if (appointment == null) {
      throw StateError('Không tìm thấy yêu cầu đặt lịch.');
    }
    final price = appointment.quoteTotalPrice;
    final duration = appointment.quoteDurationMinutes;
    if (appointment.status != 'quote_offered' ||
        price == null ||
        price <= 0 ||
        duration == null ||
        duration <= 0) {
      throw StateError('Yêu cầu chưa có báo giá hợp lệ từ tiệm.');
    }
    final open = parseTimeToMinutes(openTime);
    final start = parseTimeToMinutes(appointment.timeSlot);
    final close = parseTimeToMinutes(closeTime);
    if (start < open || start + duration > close) {
      throw StateError(
        'Thời lượng báo giá không phù hợp với giờ đóng cửa. Hãy nhắn tiệm để đổi giờ.',
      );
    }
    final times = occupiedStartTimes(appointment.timeSlot, duration);
    final slotIds = times
        .map((t) => buildSlotId(
              date: appointment.date,
              time: t,
              barberId: appointment.barberId,
            ))
        .toList(growable: false);
    if (slotIds.any((id) {
      final slot = store.slots[id];
      return slot != null && slot.isBusy && slot.appointmentId != appointmentId;
    })) {
      throw const SlotTakenException(
        'Giờ hẹn mong muốn vừa có người đặt. Hãy nhắn tiệm để chọn giờ khác.',
      );
    }
    for (var i = 0; i < slotIds.length; i++) {
      store.slots[slotIds[i]] = SlotModel(
        id: slotIds[i],
        date: appointment.date,
        timeSlot: times[i],
        barberId: appointment.barberId,
        appointmentId: appointmentId,
        userId: appointment.userId,
        status: 'booked',
      );
    }
    final updatedItems = appointment.items
        .map((item) => {
              ...item,
              'price': price,
              'durationMinutes': duration,
              'bleachPasses': appointment.quoteBleachPasses,
            })
        .toList(growable: false);
    store.update(
      appointmentId,
      (a) => a.copyWith(
        status: 'confirmed',
        items: updatedItems,
        totalPrice: price,
        totalDurationMinutes: duration,
        remainingAmount: price,
        endTime: calculateEndTime(appointment.timeSlot, duration),
        slotIds: slotIds,
      ),
    );
  }

  @override
  Future<void> confirmTransfer(String appointmentId) async {
    for (final s in store.slots.values
        .where((s) => s.appointmentId == appointmentId)
        .toList()) {
      store.slots[s.id] = SlotModel(
        id: s.id,
        date: s.date,
        timeSlot: s.timeSlot,
        barberId: s.barberId,
        appointmentId: s.appointmentId,
        userId: s.userId,
        status: 'booked',
      );
    }
    store.update(appointmentId, (a) => a.copyWith(status: 'pending'));
  }

  @override
  Future<void> cancelHold(String appointmentId) async {
    store.releaseSlots(appointmentId);
    store.update(appointmentId,
        (a) => a.copyWith(status: 'cancelled', cancelledBy: 'customer'));
  }

  @override
  Stream<AppointmentModel> watchAppointment(String appointmentId) =>
      store.watch(() => store.appointments[appointmentId]!);

  @override
  Future<int> countPending(String uid) async => store.appointments.values
      .where((a) => a.userId == uid && a.status == 'pending')
      .length;
}

class MockAppointmentRepository implements AppointmentRepository {
  MockAppointmentRepository(this.store);
  final MockStore store;

  @override
  Stream<List<AppointmentModel>> watchMyAppointments(String uid) => store.watch(
      () => store.appointments.values.where((a) => a.userId == uid).toList());

  @override
  Stream<List<AppointmentModel>> watchAll(String status) => store.watch(() =>
      store.appointments.values.where((a) => a.status == status).toList());

  @override
  Future<void> cancelByCustomer(AppointmentModel appointment) async {
    final current = store.appointments[appointment.id];
    if (current == null) {
      throw const AppointmentException('Không tìm thấy lịch hẹn.');
    }
    final outcome = AppointmentPolicy.customerCancel(
      status: current.status,
      totalPrice: current.totalPrice,
      paidAmount: current.paidAmount,
      appointmentStart: AppointmentPolicy.appointmentStart(
        current.date,
        current.timeSlot,
      ),
      now: DateTime.now(),
    );
    store.releaseSlots(current.id);
    store.update(
        current.id,
        (a) => a.copyWith(
            status: AppointmentPolicy.statusCancelled,
            cancelledBy: 'customer',
            refundAmount: outcome.refundAmount,
            refundStatus: outcome.refundStatus,
            revenueAmount: outcome.revenueAmount));
  }

  @override
  Future<void> reschedule(
      AppointmentModel appointment, String date, String time) async {
    store.releaseSlots(appointment.id);
    final slotId =
        '${appointment.barberId}_${date}_${time.replaceAll(':', '')}';
    store.slots[slotId] = SlotModel(
      id: slotId,
      date: date,
      timeSlot: time,
      barberId: appointment.barberId,
      appointmentId: appointment.id,
      userId: appointment.userId,
      status: 'booked',
    );
    store.update(
        appointment.id,
        (current) =>
            current.copyWith(date: date, timeSlot: time, slotIds: [slotId]));
  }

  @override
  Future<void> offerDyeQuote(
    String appointmentId, {
    required int bleachPasses,
    required int totalPrice,
    required int durationMinutes,
    String notes = '',
  }) async {
    store.update(
      appointmentId,
      (a) => a.copyWith(
        status: 'quote_offered',
        quoteBleachPasses: bleachPasses,
        quoteTotalPrice: totalPrice,
        quoteDurationMinutes: durationMinutes,
        quoteNotes: notes.trim(),
      ),
    );
  }

  @override
  Future<void> confirm(String id) async {
    final current = store.appointments[id];
    if (current == null) throw const AppointmentException('Không tìm thấy lịch hẹn.');
    AppointmentPolicy.ensureCanConfirm(current.status);
    store.update(
      id,
      (a) => a.copyWith(status: AppointmentPolicy.statusConfirmed),
    );
  }

  @override
  Future<void> reject(String id, String reason) async {
    final current = store.appointments[id];
    if (current == null) throw const AppointmentException('Không tìm thấy lịch hẹn.');
    AppointmentPolicy.ensureCanReject(current.status);
    final outcome = AppointmentPolicy.adminReject(
      paidAmount: current.paidAmount,
      reason: reason,
    );
    store.releaseSlots(id);
    store.update(
        id,
        (a) => a.copyWith(
            status: AppointmentPolicy.statusCancelled,
            cancelledBy: 'admin',
            cancelReason: AppointmentPolicy.cleanRejectReason(reason),
            refundAmount: outcome.refundAmount,
            refundStatus: outcome.refundStatus,
            revenueAmount: outcome.revenueAmount));
  }

  @override
  Future<void> complete(String id) async {
    final current = store.appointments[id];
    if (current == null) throw const AppointmentException('Không tìm thấy lịch hẹn.');
    AppointmentPolicy.ensureCanComplete(current.status);
    store.update(
      id,
      (a) => a.copyWith(
        status: AppointmentPolicy.statusCompleted,
        revenueAmount: AppointmentPolicy.completionRevenue(current.totalPrice),
        checkedInAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> markNoShow(String id) async {
    final current = store.appointments[id];
    if (current == null) throw const AppointmentException('Không tìm thấy lịch hẹn.');
    AppointmentPolicy.ensureCanMarkNoShow(
      status: current.status,
      appointmentStart: AppointmentPolicy.appointmentStart(
        current.date,
        current.timeSlot,
      ),
      now: DateTime.now(),
    );
    final outcome = AppointmentPolicy.noShow(
      totalPrice: current.totalPrice,
      paidAmount: current.paidAmount,
    );
    store.releaseSlots(id);
    store.update(
      id,
      (a) => a.copyWith(
        status: AppointmentPolicy.statusNoShow,
        refundAmount: outcome.refundAmount,
        refundStatus: outcome.refundStatus,
        revenueAmount: outcome.revenueAmount,
      ),
    );
  }

  @override
  Future<void> markRefunded(String id) async {
    final current = store.appointments[id];
    if (current == null) throw const AppointmentException('Không tìm thấy lịch hẹn.');
    AppointmentPolicy.ensureCanMarkRefunded(
      status: current.status,
      refundStatus: current.refundStatus,
      refundAmount: current.refundAmount,
    );
    store.update(
      id,
      (a) => a.copyWith(refundStatus: AppointmentPolicy.refunded),
    );
  }

  @override
  Future<AppointmentModel> saveAppointment(AppointmentModel appointment) async {
    final id = appointment.id.isNotEmpty ? appointment.id : store.newId();
    final now = DateTime.now();
    final slotId =
        '${appointment.barberId}_${appointment.date}_${appointment.timeSlot.replaceAll(':', '')}';
    final existing = store.appointments[id];
    final occupiesSlot = appointment.status != 'cancelled' &&
        appointment.status != 'no_show' &&
        appointment.barberId.isNotEmpty &&
        appointment.date.isNotEmpty &&
        appointment.timeSlot.isNotEmpty;
    if (occupiesSlot) {
      final current = store.slots[slotId];
      if (current != null && current.appointmentId != id) {
        throw Exception('Khung giờ này đã có lịch hẹn khác.');
      }
    }
    if (existing != null) {
      store.releaseSlots(id);
    }
    final saved = AppointmentModel.fromMap(id, {
      ...appointment.toMap(),
      'bookingCode': appointment.bookingCode.isNotEmpty
          ? appointment.bookingCode
          : 'SB${now.millisecondsSinceEpoch.toString().substring(5)}',
      'revenueAmount': appointment.status == 'completed'
          ? appointment.totalPrice
          : appointment.revenueAmount,
      'updatedAt': Timestamp.fromDate(now),
      'createdAt': Timestamp.fromDate(
          existing?.createdAt ?? appointment.createdAt ?? now),
    });
    store.appointments[id] = saved;
    if (occupiesSlot) {
      store.slots[slotId] = SlotModel(
        id: slotId,
        date: saved.date,
        timeSlot: saved.timeSlot,
        barberId: saved.barberId,
        appointmentId: id,
        userId: saved.userId,
        status: 'booked',
      );
    }
    store.notify();
    return saved;
  }

  @override
  Future<void> deleteAppointment(String id) async {
    store.releaseSlots(id);
    store.appointments.remove(id);
    store.notify();
  }

  @override
  Future<int> getRevenue(String fromDate, String toDate) async =>
      store.appointments.values
          .where((a) =>
              a.date.compareTo(fromDate) >= 0 && a.date.compareTo(toDate) <= 0)
          .fold<int>(0, (sum, a) => sum + a.revenueAmount);
}

class MockChatRepository implements ChatRepository {
  MockChatRepository(this.store);
  final MockStore store;

  String _validateText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tin nhắn không được để trống.');
    }
    if (trimmed.length > 2000) {
      throw ArgumentError('Tin nhắn vượt quá 2000 ký tự.');
    }
    return trimmed;
  }

  @override
  Stream<List<ChatMessageModel>> watchMessages(String customerId) =>
      store.watch(() => List<ChatMessageModel>.unmodifiable(
            store.chatMessages[customerId] ?? const [],
          ));

  @override
  Stream<List<ChatThreadModel>> watchThreads() => store.watch(() {
        final threads = <ChatThreadModel>[];
        for (final entry in store.chatMessages.entries) {
          if (entry.value.isEmpty) continue;
          final last = entry.value.last;
          threads.add(ChatThreadModel(
            customerId: entry.key,
            customerName: last.customerName,
            lastMessage: last.text,
            updatedAt: last.createdAt,
          ));
        }
        threads.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return threads;
      });

  @override
  Future<void> sendCustomerMessage({
    required String customerId,
    required String customerName,
    required String text,
  }) async {
    final cleaned = _validateText(text);
    final list = store.chatMessages.putIfAbsent(customerId, () => []);
    list.add(ChatMessageModel(
      id: store.newId(),
      customerId: customerId,
      customerName: customerName,
      senderId: customerId,
      senderName: customerName,
      text: cleaned,
      isFromAdmin: false,
      createdAt: DateTime.now(),
    ));
    store.notify();
  }

  @override
  Future<void> sendAdminReply({
    required String customerId,
    required String customerName,
    required String adminId,
    required String adminName,
    required String text,
  }) async {
    final cleaned = _validateText(text);
    final list = store.chatMessages.putIfAbsent(customerId, () => []);
    list.add(ChatMessageModel(
      id: store.newId(),
      customerId: customerId,
      customerName: customerName,
      senderId: adminId,
      senderName: adminName,
      text: cleaned,
      isFromAdmin: true,
      createdAt: DateTime.now(),
    ));
    store.notify();
  }
}
