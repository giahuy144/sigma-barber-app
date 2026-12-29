import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/format_utils.dart';
import '../../core/utils/slot_utils.dart';
import '../models/appointment_model.dart';
import '../models/slot_model.dart';

class SlotTakenException implements Exception {
  const SlotTakenException([this.message = 'Ô giờ vừa có người giữ']);

  final String message;

  @override
  String toString() => message;
}

/// Chủ sở hữu: TV3.
abstract class BookingRepository {
  Stream<List<SlotModel>> watchSlots(String date, String barberId);
  Future<String> createHold(AppointmentModel draft);
  Future<String> createQuoteRequest(AppointmentModel draft);
  Future<void> confirmTransfer(String appointmentId);
  Future<void> confirmBooking(String appointmentId);
  Future<void> acceptDyeQuote(
    String appointmentId, {
    required String openTime,
    required String closeTime,
  });
  Future<void> cancelHold(String appointmentId);
  Stream<AppointmentModel> watchAppointment(String appointmentId);
  Future<int> countPending(String uid);
}

class FirestoreBookingRepository implements BookingRepository {
  FirestoreBookingRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _slots =>
      _firestore.collection('slots');
  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');

  @override
  Stream<List<SlotModel>> watchSlots(String date, String barberId) => _slots
      .where('date', isEqualTo: date)
      .where('barberId', isEqualTo: barberId)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => SlotModel.fromMap(doc.id, doc.data()))
            .toList(growable: false),
      );

  @override
  Future<String> createHold(AppointmentModel draft) async {
    if (draft.slotIds.isEmpty ||
        draft.slotIds.toSet().length != draft.slotIds.length) {
      throw ArgumentError('A booking must reserve at least one time slot.');
    }
    final appointmentRef = _appointments.doc();
    final slotRefs = draft.slotIds.map(_slots.doc).toList(growable: false);
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(minutes: 10));

    await _firestore.runTransaction((transaction) async {
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in slotRefs) {
        snapshots.add(await transaction.get(ref));
      }

      for (final snapshot in snapshots) {
        if (_isBusy(snapshot.data(), now)) throw const SlotTakenException();
      }

      transaction.set(appointmentRef, {
        ...draft.copyWith(id: appointmentRef.id, expiresAt: expiresAt).toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < slotRefs.length; index++) {
        final time = _timeFromSlotId(draft.slotIds[index]);
        transaction.set(slotRefs[index], {
          'date': draft.date,
          'timeSlot': time,
          'barberId': draft.barberId,
          'appointmentId': appointmentRef.id,
          'userId': draft.userId,
          'status': 'held',
          'expiresAt': Timestamp.fromDate(expiresAt),
        });
      }
    });

    return appointmentRef.id;
  }

  @override
  Future<String> createQuoteRequest(AppointmentModel draft) async {
    if (draft.status != 'awaiting_quote' ||
        draft.slotIds.isNotEmpty ||
        draft.items.length != 1) {
      throw ArgumentError('Yêu cầu nhuộm/tẩy không hợp lệ.');
    }
    final ref = _appointments.doc();
    await ref.set({
      ...draft.copyWith(id: ref.id).toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  @override
  Future<void> confirmTransfer(String appointmentId) =>
      _confirmHold(appointmentId);

  @override
  Future<void> confirmBooking(String appointmentId) =>
      _confirmHold(appointmentId);

  @override
  Future<void> acceptDyeQuote(
    String appointmentId, {
    required String openTime,
    required String closeTime,
  }) async {
    final appointmentRef = _appointments.doc(appointmentId);
    await _firestore.runTransaction((transaction) async {
      final appointmentSnapshot = await transaction.get(appointmentRef);
      if (!appointmentSnapshot.exists) {
        throw StateError('Không tìm thấy yêu cầu đặt lịch.');
      }
      final appointment = AppointmentModel.fromMap(
        appointmentSnapshot.id,
        appointmentSnapshot.data()!,
      );
      final price = appointment.quoteTotalPrice;
      final duration = appointment.quoteDurationMinutes;
      if (appointment.status != 'quote_offered' ||
          price == null ||
          price <= 0 ||
          duration == null ||
          duration <= 0) {
        throw StateError('Yêu cầu chưa có báo giá hợp lệ từ tiệm.');
      }
      final start = parseAppointmentDateTime(
        appointment.date,
        appointment.timeSlot,
      );
      if (start == null || start.difference(DateTime.now()).inMinutes < 60) {
        throw StateError(
          'Giờ mong muốn cần còn trước ít nhất 60 phút. Hãy nhắn tiệm để chọn giờ khác.',
        );
      }
      final slotIds = _requiredSlotIds(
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

      final slotRefs = slotIds.map(_slots.doc).toList(growable: false);
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in slotRefs) {
        snapshots.add(await transaction.get(ref));
      }
      final now = DateTime.now();
      if (snapshots.any((snapshot) => _isBusy(snapshot.data(), now))) {
        throw const SlotTakenException(
          'Giờ hẹn mong muốn vừa có người đặt. Hãy nhắn tiệm để chọn giờ khác.',
        );
      }

      for (var index = 0; index < slotRefs.length; index++) {
        transaction.set(slotRefs[index], {
          'date': appointment.date,
          'timeSlot': _timeFromSlotId(slotIds[index]),
          'barberId': appointment.barberId,
          'appointmentId': appointmentId,
          'userId': appointment.userId,
          'status': 'booked',
          'expiresAt': null,
        });
      }

      final updatedItems = appointment.items
          .map((item) => {
                ...item,
                'price': price,
                'durationMinutes': duration,
                'bleachPasses': appointment.quoteBleachPasses,
              })
          .toList(growable: false);
      transaction.update(appointmentRef, {
        'status': 'confirmed',
        'items': updatedItems,
        'totalPrice': price,
        'totalDurationMinutes': duration,
        'remainingAmount': price,
        'endTime': calculateEndTime(appointment.timeSlot, duration),
        'slotIds': slotIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> _confirmHold(String appointmentId) async {
    final appointmentRef = _appointments.doc(appointmentId);
    final expired = await _firestore.runTransaction<bool>((transaction) async {
      final appointmentSnapshot = await transaction.get(appointmentRef);
      if (!appointmentSnapshot.exists) {
        throw StateError('Không tìm thấy lịch hẹn.');
      }

      final appointment = AppointmentModel.fromMap(
        appointmentSnapshot.id,
        appointmentSnapshot.data()!,
      );
      if (appointment.status == 'pending') return false;
      if (appointment.status != 'awaiting_confirmation' &&
          appointment.status != 'awaiting_payment') {
        throw StateError('Lịch hẹn không còn ở trạng thái đang giữ chỗ.');
      }

      final slotRefs = appointment.slotIds.map(_slots.doc).toList();
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in slotRefs) {
        snapshots.add(await transaction.get(ref));
      }

      final now = DateTime.now();
      if (appointment.expiresAt == null ||
          !appointment.expiresAt!.isAfter(now)) {
        for (var index = 0; index < slotRefs.length; index++) {
          if (snapshots[index].data()?['appointmentId'] == appointmentId) {
            transaction.delete(slotRefs[index]);
          }
        }
        transaction.update(appointmentRef, {
          'status': 'expired',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      }

      for (var index = 0; index < snapshots.length; index++) {
        final data = snapshots[index].data();
        if (_isBusy(data, now) && data?['appointmentId'] != appointmentId) {
          throw const SlotTakenException(
            'Khung giờ đã được người khác đặt. Vui lòng liên hệ tiệm để được hỗ trợ.',
          );
        }
      }

      for (var index = 0; index < slotRefs.length; index++) {
        final data = snapshots[index].data();
        if (data?['appointmentId'] == appointmentId) {
          transaction.update(slotRefs[index], {
            'status': 'booked',
            'expiresAt': null,
          });
        } else {
          transaction.set(slotRefs[index], {
            'date': appointment.date,
            'timeSlot': _timeFromSlotId(appointment.slotIds[index]),
            'barberId': appointment.barberId,
            'appointmentId': appointmentId,
            'userId': appointment.userId,
            'status': 'booked',
            'expiresAt': null,
          });
        }
      }
      transaction.update(appointmentRef, {
        'status': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return false;
    });
    if (expired) {
      throw StateError('Đã hết 10 phút giữ chỗ. Vui lòng đặt lại khung giờ.');
    }
  }

  @override
  Future<void> cancelHold(String appointmentId) async {
    final appointmentRef = _appointments.doc(appointmentId);
    await _firestore.runTransaction((transaction) async {
      final appointmentSnapshot = await transaction.get(appointmentRef);
      if (!appointmentSnapshot.exists) return;

      final appointment = AppointmentModel.fromMap(
        appointmentSnapshot.id,
        appointmentSnapshot.data()!,
      );
      if (appointment.status == 'cancelled') return;
      if (appointment.status != 'awaiting_confirmation') {
        throw StateError('Chỉ có thể hủy lịch đang giữ chỗ.');
      }

      final slotRefs = appointment.slotIds.map(_slots.doc).toList();
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in slotRefs) {
        snapshots.add(await transaction.get(ref));
      }

      for (var index = 0; index < slotRefs.length; index++) {
        if (snapshots[index].data()?['appointmentId'] == appointmentId) {
          transaction.delete(slotRefs[index]);
        }
      }
      transaction.update(appointmentRef, {
        'status': 'cancelled',
        'cancelledBy': 'customer',
        'refundAmount': 0,
        'refundStatus': 'none',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<AppointmentModel> watchAppointment(String appointmentId) =>
      _appointments.doc(appointmentId).snapshots().map((snapshot) {
        final data = snapshot.data();
        if (data == null) throw StateError('Không tìm thấy lịch hẹn.');
        return AppointmentModel.fromMap(snapshot.id, data);
      });

  @override
  Future<int> countPending(String uid) async {
    final snapshot = await _appointments.where('userId', isEqualTo: uid).get();
    final now = DateTime.now();
    return snapshot.docs
        .map((doc) => AppointmentModel.fromMap(doc.id, doc.data()))
        .where(
          (appointment) =>
              appointment.status == 'pending' ||
              appointment.status == 'confirmed' ||
              appointment.status == 'awaiting_quote' ||
              appointment.status == 'quote_offered' ||
              (appointment.status == 'awaiting_confirmation' &&
                  appointment.expiresAt != null &&
                  appointment.expiresAt!.isAfter(now)),
        )
        .length;
  }

  bool _isBusy(Map<String, dynamic>? data, DateTime now) {
    if (data == null) return false;
    if (data['status'] == 'booked') return true;
    if (data['status'] != 'held') return true;
    final expiry = data['expiresAt'];
    return expiry is! Timestamp || expiry.toDate().isAfter(now);
  }

  String _timeFromSlotId(String id) {
    final parts = id.split('_');
    if (parts.length < 3 || !RegExp(r'^\d{4}$').hasMatch(parts[1])) {
      throw FormatException('Invalid slot ID: $id');
    }
    return '${parts[1].substring(0, 2)}:${parts[1].substring(2)}';
  }

  List<String> _requiredSlotIds({
    required String date,
    required String startTime,
    required String barberId,
    required int durationMinutes,
    required String openTime,
    required String closeTime,
  }) {
    if (durationMinutes <= 0) return const [];
    final open = parseTimeToMinutes(openTime);
    final start = parseTimeToMinutes(startTime);
    final close = parseTimeToMinutes(closeTime);
    if (start < open || start + durationMinutes > close) return const [];
    return occupiedStartTimes(startTime, durationMinutes)
        .map((time) => buildSlotId(date: date, time: time, barberId: barberId))
        .toList(growable: false);
  }
}
