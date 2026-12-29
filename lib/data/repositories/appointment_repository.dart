// TODO (TV4): Giao tiếp trực tiếp với Firebase - watchMyAppointments, cancelByCustomer, watchAll, confirm, reject, complete, markNoShow, markRefunded, getRevenue.
import '../models/appointment_model.dart';

/// Chủ sở hữu: TV4.
abstract class AppointmentRepository {
  Stream<List<AppointmentModel>> watchMyAppointments(String uid);
  Future<void> cancelByCustomer(AppointmentModel appointment);
  Future<void> reschedule(
      AppointmentModel appointment, String date, String time);
  Stream<List<AppointmentModel>> watchAll(String status);
  Future<void> offerDyeQuote(
    String appointmentId, {
    required int bleachPasses,
    required int totalPrice,
    required int durationMinutes,
    String notes = '',
  });
  Future<void> confirm(String id);
  Future<void> reject(String id, String reason);
  Future<void> complete(String id);
  Future<void> markNoShow(String id);
  Future<void> markRefunded(String id);

  /// Thêm mới (id rỗng) hoặc cập nhật lịch hẹn do quản trị viên tạo/sửa.
  Future<AppointmentModel> saveAppointment(AppointmentModel appointment);

  /// Xoá hẳn một lịch hẹn khỏi hệ thống và giải phóng khung giờ đã giữ.
  Future<void> deleteAppointment(String id);

  /// Ngày dạng 'yyyy-MM-dd', tính cả hai đầu.
  Future<int> getRevenue(String fromDate, String toDate);
}
