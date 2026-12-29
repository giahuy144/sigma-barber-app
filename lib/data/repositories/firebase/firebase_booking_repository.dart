import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/slot_utils.dart';
import '../../models/appointment_model.dart';
import '../../models/slot_model.dart';
import '../booking_repository.dart';

class FirebaseBookingRepository implements BookingRepository {
  FirebaseBookingRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _firestore.collection('slots');

  @override
  Stream<List<SlotModel>> watchSlots(String date, String barberId) => _slots
      .where('date', isEqualTo: date)
      .where('barberId', isEqualTo: barberId)
      .snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) => SlotModel.fromMap(doc.id, doc.data()))
          .toList(growable: false));

  @override
  Future<String> createHold(AppointmentModel draft) async {
    final slotTimes = occupiedStartTimes(
      draft.timeSlot,
      draft.totalDurationMinutes,
    );
    final slotIds = draft.slotIds.isNotEmpty
        ? draft.slotIds
        : slotTimes
            .map((time) => buildSlotId(
                  date: draft.date,
                  time: time,
                  barberId: draft.barberId,
                ))
            .toList(growable: false);

    final appointmentRef = _appointments.doc();
    final expiresAt = draft.expiresAt ??
        DateTime.now().add(const Duration(minutes: AppConstants.holdMinutes));

    await _firestore.runTransaction((transaction) async {
      final slotRefs =
          slotIds.map((id) => _slots.doc(id)).toList(growable: false);
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (final snap in slotSnaps) {
        if (snap.exists && snap.data() != null) {
          final existing = SlotModel.fromMap(snap.id, snap.data()!);
          if (existing.isBusy) {
            throw SlotTakenException();
          }
        }
      }

      transaction.set(appointmentRef, {
        ...draft.toMap(),
        'id': appointmentRef.id,
        'slotIds': slotIds,
        'status': 'awaiting_payment',
        'expiresAt': Timestamp.fromDate(expiresAt),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (var i = 0; i < slotRefs.length; i++) {
        final timeSlot = i < slotTimes.length ? slotTimes[i] : draft.timeSlot;
        transaction.set(slotRefs[i], {
          'date': draft.date,
          'timeSlot': timeSlot,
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
    final appointmentRef = _appointments.doc();
    await appointmentRef.set({
      ...draft.copyWith(id: appointmentRef.id).toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return appointmentRef.id;
  }

  @override
  Future<void> confirmBooking(String appointmentId) =>
      confirmTransfer(appointmentId);

  @override
  Future<void> acceptDyeQuote(
    String appointmentId, {
    required String openTime,
    required String closeTime,
  }) async {
    final appointmentRef = _appointments.doc(appointmentId);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw StateError('Không tìm thấy yêu cầu đặt lịch.');
      }
      final appointment = AppointmentModel.fromMap(snap.id, snap.data()!);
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
      final slotTimes = occupiedStartTimes(appointment.timeSlot, duration);
      final slotIds = slotTimes
          .map((t) => buildSlotId(
                date: appointment.date,
                time: t,
                barberId: appointment.barberId,
              ))
          .toList(growable: false);
      final slotRefs = slotIds.map((id) => _slots.doc(id)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));
      for (final slotSnap in slotSnaps) {
        if (slotSnap.exists && slotSnap.data() != null) {
          final existing = SlotModel.fromMap(slotSnap.id, slotSnap.data()!);
          if (existing.isBusy && existing.appointmentId != appointmentId) {
            throw const SlotTakenException(
              'Giờ hẹn mong muốn vừa có người đặt. Hãy nhắn tiệm để chọn giờ khác.',
            );
          }
        }
      }
      for (var i = 0; i < slotRefs.length; i++) {
        transaction.set(slotRefs[i], {
          'date': appointment.date,
          'timeSlot': slotTimes[i],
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

  @override
  Future<void> confirmTransfer(String appointmentId) async {
    final appointmentRef = _appointments.doc(appointmentId);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw Exception('Không tìm thấy lịch hẹn.');
      }
      final appointment = AppointmentModel.fromMap(snap.id, snap.data()!);
      final slotRefs = appointment.slotIds.map((id) => _slots.doc(id)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      transaction.update(appointmentRef, {
        'status': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == appointmentId) {
          transaction.update(slotRefs[i], {
            'status': 'booked',
            'expiresAt': null,
          });
        }
      }
    });
  }

  @override
  Future<void> cancelHold(String appointmentId) async {
    final appointmentRef = _appointments.doc(appointmentId);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) return;
      final appointment = AppointmentModel.fromMap(snap.id, snap.data()!);
      final slotRefs = appointment.slotIds.map((id) => _slots.doc(id)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == appointmentId) {
          transaction.delete(slotRefs[i]);
        }
      }

      transaction.update(appointmentRef, {
        'status': 'cancelled',
        'cancelledBy': 'customer',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<AppointmentModel> watchAppointment(String appointmentId) =>
      _appointments
          .doc(appointmentId)
          .snapshots()
          .where((doc) => doc.exists && doc.data() != null)
          .map((doc) => AppointmentModel.fromMap(doc.id, doc.data()!));

  @override
  Future<int> countPending(String uid) async {
    final snapshot = await _appointments
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .get();
    return snapshot.docs.length;
  }
}
