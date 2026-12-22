// TODO (TV1): Model Slot (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: date (yyyy-MM-dd), timeSlot (HH:mm), barberId, appointmentId, userId, status, expiresAt.
import 'package:cloud_firestore/cloud_firestore.dart';

class SlotModel {
  final String id, date, timeSlot, barberId, appointmentId, userId;
  final String status; // 'held' | 'booked'
  final DateTime? expiresAt;

  const SlotModel({
    required this.id,
    required this.date,
    required this.timeSlot,
    required this.barberId,
    required this.appointmentId,
    required this.userId,
    required this.status,
    this.expiresAt,
  });

  bool get isBusy =>
      status == 'booked' ||
      (status == 'held' &&
          expiresAt != null &&
          expiresAt!.isAfter(DateTime.now()));

  factory SlotModel.fromMap(String id, Map<String, dynamic> m) => SlotModel(
        id: id,
        date: m['date'] ?? '',
        timeSlot: m['timeSlot'] ?? '',
        barberId: m['barberId'] ?? '',
        appointmentId: m['appointmentId'] ?? '',
        userId: m['userId'] ?? '',
        status: m['status'] ?? 'held',
        expiresAt: (m['expiresAt'] as Timestamp?)?.toDate(),
      );

  Map<String, dynamic> toMap() => {
        'date': date,
        'timeSlot': timeSlot,
        'barberId': barberId,
        'appointmentId': appointmentId,
        'userId': userId,
        'status': status,
        'expiresAt': expiresAt == null ? null : Timestamp.fromDate(expiresAt!),
      };
}
