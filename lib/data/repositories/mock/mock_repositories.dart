// TODO (TV1): Bản giả lập 4 Repository để làm song song Tuần 1.
import 'dart:async';

import '../../models/appointment_model.dart';
import '../../models/barber_model.dart';
import '../../models/chat_message_model.dart';
import '../../models/hairstyle_model.dart';
import '../../models/service_model.dart';
import '../../models/shop_info_model.dart';
import '../../models/slot_model.dart';
import '../../models/user_model.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/pricing_utils.dart';
import '../../../core/utils/slot_utils.dart';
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

class MockChatRepository implements ChatRepository {
  MockChatRepository(this.store);

  final MockStore store;

  @override
  Stream<List<ChatMessageModel>> watchMessages(String customerId) =>
      store.watch(() {
        final messages = [...?store.chatMessages[customerId]];
        messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return messages;
      });

  @override
  Stream<List<ChatThreadModel>> watchThreads() => store.watch(() {
        final threads = store.chatMessages.entries
            .where((entry) => entry.value.isNotEmpty)
            .map((entry) {
          final messages = [...entry.value]
            ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
          final last = messages.last;
          return ChatThreadModel(
            customerId: entry.key,
            customerName: messages.first.customerName,
            lastMessage: last.text,
            updatedAt: last.createdAt,
          );
        }).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return threads;
      });

  @override
  Future<void> sendCustomerMessage({
    required String customerId,
    required String customerName,
    required String text,
  }) =>
      _append(
        customerId: customerId,
        customerName: customerName,
        senderId: customerId,
        senderName: customerName,
        text: text,
        isFromAdmin: false,
      );

  @override
  Future<void> sendAdminReply({
    required String customerId,
    required String customerName,
    required String adminId,
    required String adminName,
    required String text,
  }) =>
      _append(
        customerId: customerId,
        customerName: customerName,
        senderId: adminId,
        senderName: adminName,
        text: text,
        isFromAdmin: true,
      );

  Future<void> _append({
    required String customerId,
    required String customerName,
    required String senderId,
    required String senderName,
    required String text,
    required bool isFromAdmin,
  }) async {
    final message = text.trim();
    if (message.isEmpty) throw ArgumentError('Tin nhắn không được để trống.');
    if (message.length > 2000) {
      throw ArgumentError('Tin nhắn không được vượt quá 2.000 ký tự.');
    }
    final messages = store.chatMessages.putIfAbsent(customerId, () => []);
    messages.add(
      ChatMessageModel(
        id: store.newId(),
        customerId: customerId,
        customerName: customerName,
        senderId: senderId,
        senderName: senderName,
        text: message,
        isFromAdmin: isFromAdmin,
        createdAt: DateTime.now(),
      ),
    );
    store.notify();
  }
}

/// Tài khoản thử: khach@test.com / admin@test.com, mật khẩu 123456.
class MockAuthRepository implements AuthRepository {
  final _users = <String, UserModel>{
    'khach@test.com': const UserModel(
        uid: 'u1',
        fullName: 'Khách Thử',
        phone: '0901234567',
        email: 'khach@test.com'),
    'demo@sigmabarber.vn': const UserModel(
        uid: 'demo-customer',
        fullName: 'Khách Demo',
        phone: '0901112233',
        email: 'demo@sigmabarber.vn'),
    'admin@test.com': const UserModel(
        uid: 'admin',
        fullName: 'Quản Trị',
        phone: '0907654321',
        email: 'admin@test.com'),
  };
  final _passwords = <String, String>{
    'khach@test.com': '123456',
    'demo@sigmabarber.vn': 'demo123',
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
        ServiceModel(
          id: 's04',
          name: 'Phục hồi tóc chuyên sâu',
          price: 250000,
          durationMinutes: 60,
          description: 'Bổ sung dưỡng chất, cải thiện tóc khô xơ sau hóa chất.',
        ),
        ServiceModel(
          id: AppConstants.dyeServiceId,
          name: 'Nhuộm/tẩy tóc theo tư vấn',
          price: 0,
          durationMinutes: 0,
          requiresConsultation: true,
          description:
              'Gửi yêu cầu trước; thợ tư vấn và xác nhận giá, thời lượng sau.',
        ),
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
    if (draft.slotIds.isEmpty ||
        draft.slotIds.toSet().length != draft.slotIds.length) {
      throw ArgumentError('Lịch hẹn phải có các khung giờ hợp lệ.');
    }
    if (draft.slotIds.any((id) => store.slots[id]?.isBusy ?? false)) {
      throw SlotTakenException();
    }
    final id = store.newId();
    final expiresAt = DateTime.now().add(const Duration(minutes: 10));
    store.appointments[id] = draft.copyWith(
      id: id,
      status: 'awaiting_confirmation',
      expiresAt: expiresAt,
    );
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
  Future<void> confirmBooking(String appointmentId) =>
      _confirmHold(appointmentId);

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
    if (parseAppointmentStart(appointment.date, appointment.timeSlot)
            .difference(DateTime.now())
            .inMinutes <
        60) {
      throw StateError(
        'Giờ mong muốn cần còn trước ít nhất 60 phút. Hãy nhắn tiệm để chọn giờ khác.',
      );
    }

    final slotIds = requiredSlotIds(
      date: appointment.date,
      startTime: appointment.timeSlot,
      barberId: appointment.barberId,
      durationMinutes: duration,
      openTime: openTime,
      closeTime: closeTime,
    );
    if (slotIds.isEmpty) {
      throw StateError(
        'Thời lượng báo giá không phù hợp với giờ đóng cửa. Hãy nhắn tiệm để đổi giờ.',
      );
    }
    if (slotIds.any((id) => store.slots[id]?.isBusy ?? false)) {
      throw const SlotTakenException(
        'Giờ hẹn mong muốn vừa có người đặt. Hãy nhắn tiệm để chọn giờ khác.',
      );
    }

    for (final id in slotIds) {
      final hhmm = id.split('_')[1];
      store.slots[id] = SlotModel(
        id: id,
        date: appointment.date,
        timeSlot: '${hhmm.substring(0, 2)}:${hhmm.substring(2)}',
        barberId: appointment.barberId,
        appointmentId: appointmentId,
        userId: appointment.userId,
        status: 'booked',
      );
    }
    final items = appointment.items
        .map((item) => {
              ...item,
              'price': price,
              'durationMinutes': duration,
              'bleachPasses': appointment.quoteBleachPasses,
            })
        .toList(growable: false);
    store.update(
      appointmentId,
      (current) => current.copyWith(
        status: 'confirmed',
        items: items,
        totalPrice: price,
        totalDurationMinutes: duration,
        remainingAmount: price,
        endTime: addMinutesToTime(appointment.timeSlot, duration),
        slotIds: slotIds,
      ),
    );
  }

  Future<void> _confirmHold(String appointmentId) async {
    final appointment = store.appointments[appointmentId];
    if (appointment == null) throw StateError('Không tìm thấy lịch hẹn.');
    if (appointment.status == 'pending') return;
    if (appointment.status != 'awaiting_confirmation') {
      throw StateError('Lịch hẹn không còn ở trạng thái đang giữ chỗ.');
    }
    if (appointment.expiresAt == null ||
        !appointment.expiresAt!.isAfter(DateTime.now())) {
      store.releaseSlots(appointmentId);
      store.update(appointmentId, (a) => a.copyWith(status: 'expired'));
      throw StateError('Đã hết 10 phút giữ chỗ. Vui lòng đặt lại khung giờ.');
    }
    for (final slotId in appointment.slotIds) {
      final slot = store.slots[slotId];
      if ((slot?.isBusy ?? false) && slot!.appointmentId != appointmentId) {
        throw const SlotTakenException(
          'Khung giờ đã được người khác đặt. Vui lòng liên hệ tiệm để được hỗ trợ.',
        );
      }
    }
    for (final slotId in appointment.slotIds) {
      final slot = store.slots[slotId];
      final time = slot?.timeSlot ??
          '${slotId.split('_')[1].substring(0, 2)}:${slotId.split('_')[1].substring(2)}';
      store.slots[slotId] = SlotModel(
        id: slotId,
        date: appointment.date,
        timeSlot: time,
        barberId: appointment.barberId,
        appointmentId: appointmentId,
        userId: appointment.userId,
        status: 'booked',
      );
    }
    store.update(appointmentId, (a) => a.copyWith(status: 'pending'));
  }

  @override
  Future<void> cancelHold(String appointmentId) async {
    final appointment = store.appointments[appointmentId];
    if (appointment == null) throw StateError('Không tìm thấy lịch hẹn.');
    if (appointment.status == 'cancelled') return;
    if (appointment.status != 'awaiting_confirmation') {
      throw StateError('Chỉ có thể hủy lịch đang giữ chỗ.');
    }
    store.releaseSlots(appointmentId);
    store.update(
      appointmentId,
      (a) => a.copyWith(status: 'cancelled', cancelledBy: 'customer'),
    );
  }

  @override
  Stream<AppointmentModel> watchAppointment(String appointmentId) =>
      store.watch(() => store.appointments[appointmentId]!);

  @override
  Future<int> countPending(String uid) async => store.appointments.values
      .where(
        (appointment) =>
            appointment.userId == uid &&
            (appointment.status == 'awaiting_quote' ||
                appointment.status == 'quote_offered' ||
                appointment.status == 'pending' ||
                appointment.status == 'confirmed' ||
                (appointment.status == 'awaiting_confirmation' &&
                    appointment.expiresAt != null &&
                    appointment.expiresAt!.isAfter(DateTime.now()))),
      )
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
  Future<void> offerDyeQuote(
    String appointmentId, {
    required int bleachPasses,
    required int totalPrice,
    required int durationMinutes,
    String notes = '',
  }) async {
    final appointment = store.appointments[appointmentId];
    if (appointment == null || appointment.status != 'awaiting_quote') {
      throw StateError('Yêu cầu không còn chờ báo giá.');
    }
    if (bleachPasses < 0 || totalPrice <= 0 || durationMinutes <= 0) {
      throw ArgumentError('Giá và thời lượng báo giá phải hợp lệ.');
    }
    store.update(
      appointmentId,
      (current) => current.copyWith(
        status: 'quote_offered',
        quoteBleachPasses: bleachPasses,
        quoteTotalPrice: totalPrice,
        quoteDurationMinutes: durationMinutes,
        quoteNotes: notes.trim(),
      ),
    );
  }

  @override
  Future<void> cancelByCustomer(AppointmentModel appointment) async {
    final current = store.appointments[appointment.id];
    if (current == null) throw StateError('Không tìm thấy lịch hẹn.');
    if (current.status == 'cancelled') return;
    if (!const {
      'awaiting_quote',
      'quote_offered',
      'awaiting_confirmation',
      'pending',
      'confirmed'
    }.contains(current.status)) {
      throw StateError('Lịch hẹn này không thể hủy.');
    }

    final isUnquotedRequest =
        current.status == 'awaiting_quote' || current.status == 'quote_offered';
    final appointmentTime =
        parseAppointmentStart(current.date, current.timeSlot);
    if (!isUnquotedRequest && !appointmentTime.isAfter(DateTime.now())) {
      throw StateError('Không thể hủy lịch sau khi giờ hẹn đã bắt đầu.');
    }

    store.releaseSlots(appointment.id);
    store.update(
        appointment.id,
        (a) => a.copyWith(
            status: 'cancelled',
            cancelledBy: 'customer',
            refundAmount: 0,
            refundStatus: 'none',
            revenueAmount: 0));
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
