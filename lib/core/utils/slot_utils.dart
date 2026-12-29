/// Tiện ích thuần Dart cho lưới khung giờ đặt lịch (TV3).

/// Giờ mở cửa mặc định.
const String kSlotOpenTime = '09:00';

/// Giờ đóng cửa mặc định.
const String kSlotCloseTime = '19:00';

/// Bước thời gian của mỗi ô (phút).
const int kSlotStepMinutes = 30;

/// Trạng thái khả dụng của một ô giờ.
enum SlotAvailability {
  /// Có thể chọn.
  available,

  /// Ô đã qua (chọn ngày hôm nay và giờ bắt đầu <= hiện tại).
  past,

  /// Ô đang được giữ (`held` còn hạn) hoặc đã đặt (`booked`), hoặc một trong
  /// các ô liên tiếp cần dùng đang bận.
  busy,

  /// Giờ kết thúc vượt quá giờ đóng cửa.
  exceedsClosing,

  /// Không đủ số ô liên tiếp (ví dụ ô không nằm trong lưới).
  insufficientConsecutive,
}

/// Đổi `HH:mm` thành số phút từ 00:00. Ném [FormatException] nếu sai định dạng.
int parseTimeToMinutes(String time) {
  final parts = time.trim().split(':');
  if (parts.length != 2) {
    throw FormatException('Giờ không hợp lệ (cần HH:mm)', time);
  }
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    throw FormatException('Giờ không hợp lệ (cần HH:mm)', time);
  }
  return hour * 60 + minute;
}

/// Đổi số phút từ 00:00 thành chuỗi `HH:mm`.
String formatMinutesToTime(int totalMinutes) {
  final normalized = ((totalMinutes % (24 * 60)) + (24 * 60)) % (24 * 60);
  final hour = (normalized ~/ 60).toString().padLeft(2, '0');
  final minute = (normalized % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// Sinh danh sách ô giờ từ [openTime] đến trước [closeTime] theo bước
/// [stepMinutes]. Mặc định `09:00` → `18:30` (bước 30 phút, 20 ô), vì ô bắt
/// đầu lúc `19:00` sẽ vượt giờ đóng cửa.
List<String> generateTimeSlots({
  String openTime = kSlotOpenTime,
  String closeTime = kSlotCloseTime,
  int stepMinutes = kSlotStepMinutes,
}) {
  if (stepMinutes <= 0) {
    throw ArgumentError.value(stepMinutes, 'stepMinutes', 'Phải lớn hơn 0');
  }
  final open = parseTimeToMinutes(openTime);
  final close = parseTimeToMinutes(closeTime);
  if (open >= close) return const [];
  final result = <String>[];
  for (var current = open; current < close; current += stepMinutes) {
    result.add(formatMinutesToTime(current));
  }
  return result;
}

/// Số ô liên tiếp cần khóa cho [durationMinutes] (làm tròn lên theo bước).
int requiredSlotCount(
  int durationMinutes, {
  int stepMinutes = kSlotStepMinutes,
}) {
  if (stepMinutes <= 0) {
    throw ArgumentError.value(stepMinutes, 'stepMinutes', 'Phải lớn hơn 0');
  }
  if (durationMinutes <= 0) return 0;
  return (durationMinutes / stepMinutes).ceil();
}

/// Danh sách các ô giờ liên tiếp bắt đầu từ [startTime] cho
/// [durationMinutes] (ví dụ 45 phút → 2 ô: `09:00`, `09:30`).
List<String> occupiedStartTimes(
  String startTime,
  int durationMinutes, {
  int stepMinutes = kSlotStepMinutes,
}) {
  final start = parseTimeToMinutes(startTime);
  final count = requiredSlotCount(durationMinutes, stepMinutes: stepMinutes);
  return List.generate(
    count,
    (index) => formatMinutesToTime(start + index * stepMinutes),
  );
}

/// Giờ kết thúc dự kiến (`HH:mm`) từ [startTime] + [durationMinutes].
String calculateEndTime(String startTime, int durationMinutes) {
  final start = parseTimeToMinutes(startTime);
  final duration = durationMinutes < 0 ? 0 : durationMinutes;
  return formatMinutesToTime(start + duration);
}

/// Ô [time] trong ngày [date] đã qua so với [now] hay chưa.
///
/// Ô bắt đầu đúng thời điểm hiện tại được coi là đã qua.
bool isSlotPast({
  required DateTime date,
  required String time,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final day = DateTime(date.year, date.month, date.day);
  final today = DateTime(reference.year, reference.month, reference.day);
  if (day.isBefore(today)) return true;
  if (day.isAfter(today)) return false;
  final startMinutes = parseTimeToMinutes(time);
  final nowMinutes = reference.hour * 60 + reference.minute;
  return startMinutes <= nowMinutes;
}

/// Giờ kết thúc của ô [startTime] + [durationMinutes] có vượt [closeTime]?
bool exceedsClosingTime({
  required String startTime,
  required int durationMinutes,
  String closeTime = kSlotCloseTime,
}) {
  final start = parseTimeToMinutes(startTime);
  final close = parseTimeToMinutes(closeTime);
  final duration = durationMinutes < 0 ? 0 : durationMinutes;
  return start + duration > close;
}

/// Kiểm tra chi tiết một ô giờ có chọn được hay không.
///
/// [busyTimes] là tập các mốc `HH:mm` đang bận (held còn hạn / booked).
SlotAvailability checkSlotAvailability({
  required String time,
  required DateTime date,
  required int durationMinutes,
  required Set<String> busyTimes,
  String closeTime = kSlotCloseTime,
  DateTime? now,
  List<String>? grid,
  int stepMinutes = kSlotStepMinutes,
}) {
  if (busyTimes.contains(time)) return SlotAvailability.busy;
  if (isSlotPast(date: date, time: time, now: now)) {
    return SlotAvailability.past;
  }
  final duration = durationMinutes < 0 ? 0 : durationMinutes;
  if (duration == 0) return SlotAvailability.available;

  final start = parseTimeToMinutes(time);
  final close = parseTimeToMinutes(closeTime);
  if (start + duration > close) return SlotAvailability.exceedsClosing;

  final needed = occupiedStartTimes(time, duration, stepMinutes: stepMinutes);
  final allowedGrid =
      grid ?? generateTimeSlots(closeTime: closeTime, stepMinutes: stepMinutes);
  for (final slot in needed) {
    if (!allowedGrid.contains(slot)) {
      return SlotAvailability.insufficientConsecutive;
    }
    if (busyTimes.contains(slot)) return SlotAvailability.busy;
    if (isSlotPast(date: date, time: slot, now: now)) {
      return SlotAvailability.past;
    }
  }
  return SlotAvailability.available;
}

/// `true` nếu ô giờ có thể chọn.
bool isSlotAvailable({
  required String time,
  required DateTime date,
  required int durationMinutes,
  required Set<String> busyTimes,
  String closeTime = kSlotCloseTime,
  DateTime? now,
  List<String>? grid,
  int stepMinutes = kSlotStepMinutes,
}) =>
    checkSlotAvailability(
      time: time,
      date: date,
      durationMinutes: durationMinutes,
      busyTimes: busyTimes,
      closeTime: closeTime,
      now: now,
      grid: grid,
      stepMinutes: stepMinutes,
    ) ==
    SlotAvailability.available;

/// Chuẩn `slotId = '${date}_${HHmm}_${barberId}'`.
String buildSlotId({
  required String date,
  required String time,
  required String barberId,
}) {
  final minutes = parseTimeToMinutes(time);
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '${date}_$hour$minute' '_$barberId';
}
