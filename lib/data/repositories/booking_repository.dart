// TODO (TV3): Giao tiếp trực tiếp với Firebase - watchSlots, createHold, confirmTransfer, cancelHold, watchAppointment.
import '../models/appointment_model.dart';
import '../models/slot_model.dart';

class SlotTakenException implements Exception {
  @override
  String toString() => 'Ô giờ vừa có người giữ';
}

/// Chủ sở hữu: TV3.
abstract class BookingRepository {
  Stream<List<SlotModel>> watchSlots(String date, String barberId);

  /// Trả về appointmentId. Ném SlotTakenException nếu trùng giờ.
  Future<String> createHold(AppointmentModel draft);
  Future<void> confirmTransfer(String appointmentId);
  Future<void> cancelHold(String appointmentId);
  Stream<AppointmentModel> watchAppointment(String appointmentId);
  Future<int> countPending(String uid);
}
