// TODO (TV1): Bản giả lập 4 Repository để làm song song Tuần 1.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/appointment_model.dart';
import '../../models/barber_model.dart';
import '../../models/hairstyle_model.dart';
import '../../models/service_model.dart';
import '../../models/shop_info_model.dart';
import '../../models/slot_model.dart';
import '../../models/user_model.dart';
import '../../models/time_slot_model.dart';
import '../appointment_repository.dart';
import '../auth_repository.dart';
import '../booking_repository.dart';
import '../salon_repository.dart';

/// Kho dữ liệu giả dùng chung, để đơn do TV3 tạo hiện ra ở màn của TV2 và TV4.
/// Dữ liệu mất khi tắt app.
class MockStore {
  final appointments = <String, AppointmentModel>{};
  final slots = <String, SlotModel>{};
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

class MockSalonRepository implements SalonRepository {
  List<ServiceModel>? _services;
  List<BarberModel>? _barbers;
  List<HairstyleModel>? _hairstyles;
  List<TimeSlotModel>? _timeSlots;
  ShopInfoModel? _shopInfo;

  Future<void> _load() async {
    if (_services != null) return;
    final serviceJson =
        jsonDecode(await rootBundle.loadString('assets/data/services.json'))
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
    final shopJson = jsonDecode(
        await rootBundle.loadString('assets/data/shop_info.json')) as Map;
    _services = serviceJson
        .map((item) => ServiceModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _barbers = barberJson
        .map((item) => BarberModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _hairstyles = styleJson
        .map((item) => HairstyleModel.fromMap(
            item['id'] as String, Map<String, dynamic>.from(item as Map)))
        .toList();
    _timeSlots = slotJson
        .map((item) =>
            TimeSlotModel.fromMap(Map<String, dynamic>.from(item as Map)))
        .toList();
    _shopInfo = ShopInfoModel.fromMap(Map<String, dynamic>.from(shopJson));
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
  }

  @override
  Future<void> deleteService(String id) async {
    await _load();
    _services!.removeWhere((service) => service.id == id);
  }

  @override
  Future<List<HairstyleModel>> getHairstyles() async {
    await _load();
    return List.unmodifiable(_hairstyles!);
  }

  @override
  Future<List<BarberModel>> getBarbers() async {
    await _load();
    return _barbers!.where((barber) => barber.isActive).toList();
  }

  @override
  Future<ShopInfoModel> getShopInfo() async {
    await _load();
    return _shopInfo!;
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
    for (final slotId in draft.slotIds) {
      store.slots[slotId] = SlotModel(
        id: slotId,
        date: draft.date,
        timeSlot: draft.timeSlot,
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

  // Bản giả luôn hoàn đủ; chính sách mục 4.6 do TV4 viết ở bản thật.
  @override
  Future<void> cancelByCustomer(AppointmentModel appointment) async {
    store.releaseSlots(appointment.id);
    store.update(
        appointment.id,
        (a) => a.copyWith(
            status: 'cancelled',
            cancelledBy: 'customer',
            refundAmount: a.paidAmount,
            refundStatus: 'refund_pending'));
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
  Future<void> confirm(String id) async =>
      store.update(id, (a) => a.copyWith(status: 'confirmed'));

  @override
  Future<void> reject(String id, String reason) async {
    store.releaseSlots(id);
    store.update(
        id,
        (a) => a.copyWith(
            status: 'cancelled', cancelledBy: 'admin', cancelReason: reason));
  }

  @override
  Future<void> complete(String id) async => store.update(
      id,
      (a) => a.copyWith(
          status: 'completed',
          revenueAmount: a.totalPrice,
          checkedInAt: DateTime.now()));

  @override
  Future<void> markNoShow(String id) async {
    store.releaseSlots(id);
    store.update(id, (a) => a.copyWith(status: 'no_show'));
  }

  @override
  Future<void> markRefunded(String id) async =>
      store.update(id, (a) => a.copyWith(refundStatus: 'refunded'));

  @override
  Future<int> getRevenue(String fromDate, String toDate) async =>
      store.appointments.values
          .where((a) =>
              a.date.compareTo(fromDate) >= 0 && a.date.compareTo(toDate) <= 0)
          .fold<int>(0, (sum, a) => sum + a.revenueAmount);
}
