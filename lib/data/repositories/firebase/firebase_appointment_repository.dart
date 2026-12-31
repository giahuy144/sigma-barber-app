import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/appointment_policy.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/slot_utils.dart';
import '../../models/appointment_model.dart';
import '../../models/slot_model.dart';
import '../appointment_repository.dart';

class FirebaseAppointmentRepository implements AppointmentRepository {
  FirebaseAppointmentRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _firestore.collection('slots');

  static bool _occupiesSlot(String status) =>
      status != 'cancelled' && status != 'no_show';

  static List<AppointmentModel> _sortAppointments(
      List<AppointmentModel> items) {
    items.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byTime = a.timeSlot.compareTo(b.timeSlot);
      if (byTime != 0) return byTime;
      return a.bookingCode.compareTo(b.bookingCode);
    });
    return items;
  }

  @override
  Stream<List<AppointmentModel>> watchMyAppointments(String uid) =>
      _appointments.where('userId', isEqualTo: uid).snapshots().map((snapshot) {
        final items = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.id, doc.data()))
            .toList();
        return _sortAppointments(items);
      });

  @override
  Stream<List<AppointmentModel>> watchAll(String status) => _appointments
          .where('status', isEqualTo: status)
          .snapshots()
          .map((snapshot) {
        final items = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.id, doc.data()))
            .toList();
        return _sortAppointments(items);
      });

  @override
  Future<void> cancelByCustomer(AppointmentModel appointment) async {
    final appointmentRef = _appointments.doc(appointment.id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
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

      final slotRefs = current.slotIds.map((id) => _slots.doc(id)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == current.id) {
          transaction.delete(slotRefs[i]);
        }
      }

      transaction.update(appointmentRef, {
        'status': AppointmentPolicy.statusCancelled,
        'cancelledBy': 'customer',
        'refundAmount': outcome.refundAmount,
        'refundStatus': outcome.refundStatus,
        'revenueAmount': outcome.revenueAmount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> reschedule(
    AppointmentModel appointment,
    String date,
    String time,
  ) async {
    final duration = appointment.totalDurationMinutes > 0
        ? appointment.totalDurationMinutes
        : kSlotStepMinutes;
    final newTimes = occupiedStartTimes(time, duration);
    final newSlotIds = newTimes
        .map((t) => buildSlotId(
              date: date,
              time: t,
              barberId: appointment.barberId,
            ))
        .toList(growable: false);
    final newEndTime = calculateEndTime(time, duration);
    final appointmentRef = _appointments.doc(appointment.id);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw Exception('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);

      final oldRefs = current.slotIds.map((id) => _slots.doc(id)).toList();
      final newRefs = newSlotIds.map((id) => _slots.doc(id)).toList();
      final oldSnaps = await Future.wait(oldRefs.map(transaction.get));
      final newSnaps = await Future.wait(newRefs.map(transaction.get));

      for (final slotSnap in newSnaps) {
        if (slotSnap.exists && slotSnap.data() != null) {
          final existing = SlotModel.fromMap(slotSnap.id, slotSnap.data()!);
          if (existing.appointmentId != appointment.id && existing.isBusy) {
            throw Exception('Khung giờ mới đã có lịch hẹn khác.');
          }
        }
      }

      for (var i = 0; i < oldRefs.length; i++) {
        final slotSnap = oldSnaps[i];
        if (!newSlotIds.contains(oldRefs[i].id) &&
            slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == appointment.id) {
          transaction.delete(oldRefs[i]);
        }
      }

      final slotStatus =
          current.status == 'awaiting_payment' ? 'held' : 'booked';
      for (var i = 0; i < newRefs.length; i++) {
        transaction.set(newRefs[i], {
          'date': date,
          'timeSlot': newTimes[i],
          'barberId': current.barberId,
          'appointmentId': appointment.id,
          'userId': current.userId,
          'status': slotStatus,
          'expiresAt':
              current.status == 'awaiting_payment' && current.expiresAt != null
                  ? Timestamp.fromDate(current.expiresAt!)
                  : null,
        });
      }

      transaction.update(appointmentRef, {
        'date': date,
        'timeSlot': time,
        'endTime': newEndTime,
        'slotIds': newSlotIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> offerDyeQuote(
    String appointmentId, {
    required int bleachPasses,
    required int totalPrice,
    required int durationMinutes,
    String notes = '',
  }) async {
    await _appointments.doc(appointmentId).update({
      'status': 'quote_offered',
      'quoteBleachPasses': bleachPasses,
      'quoteTotalPrice': totalPrice,
      'quoteDurationMinutes': durationMinutes,
      'quoteNotes': notes.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> confirm(String id) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
      AppointmentPolicy.ensureCanConfirm(current.status);
      transaction.update(appointmentRef, {
        'status': AppointmentPolicy.statusConfirmed,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> reject(String id, String reason) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
      AppointmentPolicy.ensureCanReject(current.status);
      final outcome = AppointmentPolicy.adminReject(
        paidAmount: current.paidAmount,
        reason: reason,
      );
      final slotRefs = current.slotIds.map((s) => _slots.doc(s)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == current.id) {
          transaction.delete(slotRefs[i]);
        }
      }

      transaction.update(appointmentRef, {
        'status': AppointmentPolicy.statusCancelled,
        'cancelledBy': 'admin',
        'cancelReason': AppointmentPolicy.cleanRejectReason(reason),
        'refundAmount': outcome.refundAmount,
        'refundStatus': outcome.refundStatus,
        'revenueAmount': outcome.revenueAmount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> complete(String id) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
      AppointmentPolicy.ensureCanComplete(current.status);
      transaction.update(appointmentRef, {
        'status': AppointmentPolicy.statusCompleted,
        'revenueAmount': AppointmentPolicy.completionRevenue(current.totalPrice),
        'checkedInAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> markNoShow(String id) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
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
      final slotRefs = current.slotIds.map((s) => _slots.doc(s)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == current.id) {
          transaction.delete(slotRefs[i]);
        }
      }

      transaction.update(appointmentRef, {
        'status': AppointmentPolicy.statusNoShow,
        'refundAmount': outcome.refundAmount,
        'refundStatus': outcome.refundStatus,
        'revenueAmount': outcome.revenueAmount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> markRefunded(String id) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) {
        throw const AppointmentException('Không tìm thấy lịch hẹn.');
      }
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
      AppointmentPolicy.ensureCanMarkRefunded(
        status: current.status,
        refundStatus: current.refundStatus,
        refundAmount: current.refundAmount,
      );
      transaction.update(appointmentRef, {
        'refundStatus': AppointmentPolicy.refunded,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<AppointmentModel> saveAppointment(AppointmentModel appointment) async {
    final appointmentRef = appointment.id.isNotEmpty
        ? _appointments.doc(appointment.id)
        : _appointments.doc();
    final id = appointmentRef.id;
    final now = DateTime.now();

    final occupies = _occupiesSlot(appointment.status) &&
        appointment.barberId.isNotEmpty &&
        appointment.date.isNotEmpty &&
        appointment.timeSlot.isNotEmpty;

    final duration = appointment.totalDurationMinutes > 0
        ? appointment.totalDurationMinutes
        : kSlotStepMinutes;
    final newTimes = occupies
        ? occupiedStartTimes(appointment.timeSlot, duration)
        : const <String>[];
    final newSlotIds = occupies
        ? newTimes
            .map((t) => buildSlotId(
                  date: appointment.date,
                  time: t,
                  barberId: appointment.barberId,
                ))
            .toList(growable: false)
        : const <String>[];
    final endTime = occupies
        ? calculateEndTime(appointment.timeSlot, duration)
        : appointment.endTime;
    final bookingCode = appointment.bookingCode.isNotEmpty
        ? appointment.bookingCode
        : generateBookingCode(now);
    final revenueAmount = appointment.status == 'completed'
        ? appointment.totalPrice
        : appointment.revenueAmount;

    await _firestore.runTransaction((transaction) async {
      final existingSnap = await transaction.get(appointmentRef);
      final existingSlots = existingSnap.exists && existingSnap.data() != null
          ? List<String>.from(existingSnap.data()!['slotIds'] ?? const [])
          : const <String>[];

      final oldRefs = existingSlots.map((s) => _slots.doc(s)).toList();
      final newRefs = newSlotIds.map((s) => _slots.doc(s)).toList();
      final oldSnaps = await Future.wait(oldRefs.map(transaction.get));
      final newSnaps = await Future.wait(newRefs.map(transaction.get));

      if (occupies) {
        for (final slotSnap in newSnaps) {
          if (slotSnap.exists && slotSnap.data() != null) {
            final currentSlot =
                SlotModel.fromMap(slotSnap.id, slotSnap.data()!);
            if (currentSlot.appointmentId != id && currentSlot.isBusy) {
              throw Exception('Khung giờ này đã có lịch hẹn khác.');
            }
          }
        }
      }

      for (var i = 0; i < oldRefs.length; i++) {
        final slotSnap = oldSnaps[i];
        if (!newSlotIds.contains(oldRefs[i].id) &&
            slotSnap.exists &&
            slotSnap.data()?['appointmentId'] == id) {
          transaction.delete(oldRefs[i]);
        }
      }

      final payload = {
        ...appointment.toMap(),
        'id': id,
        'bookingCode': bookingCode,
        'endTime': endTime,
        'slotIds': newSlotIds,
        'revenueAmount': revenueAmount,
        'updatedAt': FieldValue.serverTimestamp(),
        if (!existingSnap.exists) 'createdAt': FieldValue.serverTimestamp(),
      };
      transaction.set(appointmentRef, payload, SetOptions(merge: true));

      if (occupies) {
        for (var i = 0; i < newRefs.length; i++) {
          transaction.set(newRefs[i], {
            'date': appointment.date,
            'timeSlot': newTimes[i],
            'barberId': appointment.barberId,
            'appointmentId': id,
            'userId': appointment.userId,
            'status': 'booked',
            'expiresAt': null,
          });
        }
      }
    });

    return AppointmentModel.fromMap(id, {
      ...appointment.toMap(),
      'id': id,
      'bookingCode': bookingCode,
      'endTime': endTime,
      'slotIds': newSlotIds,
      'revenueAmount': revenueAmount,
      'updatedAt': Timestamp.fromDate(now),
      'createdAt': Timestamp.fromDate(appointment.createdAt ?? now),
    });
  }

  @override
  Future<void> deleteAppointment(String id) async {
    final appointmentRef = _appointments.doc(id);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(appointmentRef);
      if (!snap.exists || snap.data() == null) return;
      final current = AppointmentModel.fromMap(snap.id, snap.data()!);
      final slotRefs = current.slotIds.map((s) => _slots.doc(s)).toList();
      final slotSnaps = await Future.wait(slotRefs.map(transaction.get));

      for (var i = 0; i < slotRefs.length; i++) {
        final slotSnap = slotSnaps[i];
        if (slotSnap.exists && slotSnap.data()?['appointmentId'] == id) {
          transaction.delete(slotRefs[i]);
        }
      }

      transaction.delete(appointmentRef);
    });
  }

  @override
  Future<int> getRevenue(String fromDate, String toDate) async {
    final snapshot = await _appointments
        .where('date', isGreaterThanOrEqualTo: fromDate)
        .where('date', isLessThanOrEqualTo: toDate)
        .get();
    var total = 0;
    for (final doc in snapshot.docs) {
      final value = doc.data()['revenueAmount'];
      if (value is num) {
        total += value.toInt();
      }
    }
    return total;
  }
}
