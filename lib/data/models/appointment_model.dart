// TODO (TV1): Model Appointment (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, bookingCode, userId, customerName, customerPhone, barberId, barberName, items, totalPrice, totalDurationMinutes, date, timeSlot, endTime, slotIds, paymentOption, paidAmount, remainingAmount, transferNote, status (awaiting_payment | pending | confirmed | completed | cancelled | no_show), expiresAt, cancelReason, cancelledBy, refundAmount, refundStatus, revenueAmount, checkedInAt, createdAt, updatedAt.
import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String id,
      bookingCode,
      userId,
      customerName,
      customerPhone,
      customerEmail,
      barberId,
      barberName;

  /// Bản chụp: {serviceId, name, price, durationMinutes}
  final List<Map<String, dynamic>> items;
  final int totalPrice, totalDurationMinutes, paidAmount, remainingAmount;
  final String date, timeSlot, endTime;
  final List<String> slotIds;
  final String paymentOption; // 'full' | 'deposit_30'
  final String transferNote;
  final String
      status; // awaiting_payment | pending | confirmed | completed | cancelled | no_show
  final String refundStatus; // none | refund_pending | refunded
  final String? cancelReason, cancelledBy;
  final int refundAmount, revenueAmount;
  final DateTime? expiresAt, checkedInAt, createdAt, updatedAt;

  const AppointmentModel({
    this.id = '',
    required this.bookingCode,
    required this.userId,
    required this.customerName,
    required this.customerPhone,
    this.customerEmail = '',
    required this.barberId,
    required this.barberName,
    required this.items,
    required this.totalPrice,
    required this.totalDurationMinutes,
    required this.paidAmount,
    required this.remainingAmount,
    required this.date,
    required this.timeSlot,
    required this.endTime,
    required this.slotIds,
    required this.paymentOption,
    required this.transferNote,
    this.status = 'awaiting_payment',
    this.refundStatus = 'none',
    this.cancelReason,
    this.cancelledBy,
    this.refundAmount = 0,
    this.revenueAmount = 0,
    this.expiresAt,
    this.checkedInAt,
    this.createdAt,
    this.updatedAt,
  });

  static DateTime? _date(dynamic v) => (v as Timestamp?)?.toDate();
  static Timestamp? _ts(DateTime? d) =>
      d == null ? null : Timestamp.fromDate(d);

  factory AppointmentModel.fromMap(String id, Map<String, dynamic> m) =>
      AppointmentModel(
        id: id,
        bookingCode: m['bookingCode'] ?? '',
        userId: m['userId'] ?? '',
        customerName: m['customerName'] ?? '',
        customerPhone: m['customerPhone'] ?? '',
        customerEmail: m['customerEmail'] ?? '',
        barberId: m['barberId'] ?? '',
        barberName: m['barberName'] ?? '',
        items: List<Map<String, dynamic>>.from(
            (m['items'] ?? const []).map((e) => Map<String, dynamic>.from(e))),
        totalPrice: m['totalPrice'] ?? 0,
        totalDurationMinutes: m['totalDurationMinutes'] ?? 0,
        paidAmount: m['paidAmount'] ?? 0,
        remainingAmount: m['remainingAmount'] ?? 0,
        date: m['date'] ?? '',
        timeSlot: m['timeSlot'] ?? '',
        endTime: m['endTime'] ?? '',
        slotIds: List<String>.from(m['slotIds'] ?? const []),
        paymentOption: m['paymentOption'] ?? 'full',
        transferNote: m['transferNote'] ?? '',
        status: m['status'] ?? 'awaiting_payment',
        refundStatus: m['refundStatus'] ?? 'none',
        cancelReason: m['cancelReason'],
        cancelledBy: m['cancelledBy'],
        refundAmount: m['refundAmount'] ?? 0,
        revenueAmount: m['revenueAmount'] ?? 0,
        expiresAt: _date(m['expiresAt']),
        checkedInAt: _date(m['checkedInAt']),
        createdAt: _date(m['createdAt']),
        updatedAt: _date(m['updatedAt']),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'bookingCode': bookingCode,
        'userId': userId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerEmail': customerEmail,
        'barberId': barberId,
        'barberName': barberName,
        'items': items,
        'totalPrice': totalPrice,
        'totalDurationMinutes': totalDurationMinutes,
        'paidAmount': paidAmount,
        'remainingAmount': remainingAmount,
        'date': date,
        'timeSlot': timeSlot,
        'endTime': endTime,
        'slotIds': slotIds,
        'paymentOption': paymentOption,
        'transferNote': transferNote,
        'status': status,
        'refundStatus': refundStatus,
        'cancelReason': cancelReason,
        'cancelledBy': cancelledBy,
        'refundAmount': refundAmount,
        'revenueAmount': revenueAmount,
        'expiresAt': _ts(expiresAt),
        'checkedInAt': _ts(checkedInAt),
        'createdAt': _ts(createdAt),
        'updatedAt': _ts(updatedAt),
      };

  AppointmentModel copyWith({
    String? id,
    String? status,
    String? refundStatus,
    String? cancelReason,
    String? cancelledBy,
    int? refundAmount,
    int? revenueAmount,
    DateTime? expiresAt,
    DateTime? checkedInAt,
    String? date,
    String? timeSlot,
    String? endTime,
    List<String>? slotIds,
  }) =>
      AppointmentModel.fromMap(id ?? this.id, {
        ...toMap(),
        if (status != null) 'status': status,
        if (refundStatus != null) 'refundStatus': refundStatus,
        if (cancelReason != null) 'cancelReason': cancelReason,
        if (cancelledBy != null) 'cancelledBy': cancelledBy,
        if (refundAmount != null) 'refundAmount': refundAmount,
        if (revenueAmount != null) 'revenueAmount': revenueAmount,
        if (expiresAt != null) 'expiresAt': _ts(expiresAt),
        if (checkedInAt != null) 'checkedInAt': _ts(checkedInAt),
        if (date != null) 'date': date,
        if (timeSlot != null) 'timeSlot': timeSlot,
        if (endTime != null) 'endTime': endTime,
        if (slotIds != null) 'slotIds': slotIds,
      });
}
