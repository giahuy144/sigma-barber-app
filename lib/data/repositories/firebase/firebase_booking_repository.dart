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
