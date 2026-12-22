// TODO (TV1): Bản giả lập 4 Repository để làm song song Tuần 1.
import 'dart:async';

import '../../models/appointment_model.dart';
import '../../models/barber_model.dart';
import '../../models/hairstyle_model.dart';
import '../../models/service_model.dart';
import '../../models/shop_info_model.dart';
import '../../models/slot_model.dart';
import '../../models/user_model.dart';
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
    if (_passwords[email] != password)
      throw Exception('Sai email hoặc mật khẩu');
    return _current = _users[email]!;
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
  @override
  Future<List<ServiceModel>> getServices() async => const [
        ServiceModel(
            id: 's01', name: 'Cắt tóc nam', price: 100000, durationMinutes: 45),
        ServiceModel(
            id: 's02',
            name: 'Cắt + gội + tạo kiểu',
            price: 150000,
            durationMinutes: 60),
        ServiceModel(
            id: 's03', name: 'Uốn tóc', price: 350000, durationMinutes: 90),
      ];

  @override
  Future<List<HairstyleModel>> getHairstyles() async => const [
        HairstyleModel(
            id: 'h01',
            name: 'Side Part',
            imageUrl: '',
            tag: 'Lịch lãm',
            description: 'Kiểu tóc Side Part lịch lãm'),
        HairstyleModel(
            id: 'h02',
            name: 'Undercut',
            imageUrl: '',
            tag: 'Cá tính',
            description: 'Kiểu tóc Undercut cá tính'),
        HairstyleModel(
            id: 'h03',
            name: 'Mohican',
            imageUrl: '',
            tag: 'Trẻ trung',
            description: 'Kiểu tóc Mohican trẻ trung'),
      ];

  @override
  Future<List<BarberModel>> getBarbers() async => const [
        BarberModel(id: 'b01', name: 'Thợ Nam'),
        BarberModel(id: 'b02', name: 'Thợ Hùng')
      ];

  @override
  Future<ShopInfoModel> getShopInfo() async => const ShopInfoModel(
      name: 'Barber Shop',
      address: '123 Đường ABC, TP.HCM',
      hotline: '0900000000');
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
      final hhmm = slotId.split('_')[1];
      store.slots[slotId] = SlotModel(
        id: slotId,
        date: draft.date,
        timeSlot: '${hhmm.substring(0, 2)}:${hhmm.substring(2)}',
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
