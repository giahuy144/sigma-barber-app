const int bookingSlotMinutes = 15;

List<String> generateTimeSlots({
  String openTime = '09:00',
  String closeTime = '19:00',
  int intervalMinutes = bookingSlotMinutes,
}) {
  final open = _minutesFromTime(openTime);
  final close = _minutesFromTime(closeTime);
  if (intervalMinutes <= 0 || close <= open) return const [];

  return [
    for (var minute = open; minute < close; minute += intervalMinutes)
      _timeFromMinutes(minute),
  ];
}

List<String> requiredSlotIds({
  required String date,
  required String startTime,
  required String barberId,
  required int durationMinutes,
  String openTime = '09:00',
  String closeTime = '19:00',
  int intervalMinutes = bookingSlotMinutes,
}) {
  if (durationMinutes <= 0 || intervalMinutes <= 0 || barberId.isEmpty) {
    return const [];
  }

  final start = _minutesFromTime(startTime);
  final open = _minutesFromTime(openTime);
  final close = _minutesFromTime(closeTime);
  if (start < open ||
      (start - open) % intervalMinutes != 0 ||
      start + durationMinutes > close) {
    return const [];
  }

  final slotCount = (durationMinutes + intervalMinutes - 1) ~/ intervalMinutes;
  final ids = <String>[];
  for (var index = 0; index < slotCount; index++) {
    final time = _timeFromMinutes(start + index * intervalMinutes);
    ids.add(slotId(date, time, barberId));
  }
  return ids;
}

String slotId(String date, String time, String barberId) =>
    '${date}_${time.replaceAll(':', '')}_$barberId';

bool canStartAt({
  required String date,
  required String startTime,
  required String barberId,
  required int durationMinutes,
  required Set<String> busySlotIds,
  required DateTime now,
  String openTime = '09:00',
  String closeTime = '19:00',
  int minLeadMinutes = 60,
}) {
  final ids = requiredSlotIds(
    date: date,
    startTime: startTime,
    barberId: barberId,
    durationMinutes: durationMinutes,
    openTime: openTime,
    closeTime: closeTime,
  );
  if (ids.isEmpty || ids.any(busySlotIds.contains)) return false;

  final selectedDate = DateTime.tryParse(date);
  if (selectedDate == null) return false;
  final start = _minutesFromTime(startTime);
  final startDateTime = DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day,
    start ~/ 60,
    start % 60,
  );

  if (selectedDate.year == now.year &&
      selectedDate.month == now.month &&
      selectedDate.day == now.day) {
    return startDateTime.difference(now).inMinutes >= minLeadMinutes;
  }
  return startDateTime.isAfter(now);
}

String addMinutesToTime(String time, int minutes) =>
    _timeFromMinutes(_minutesFromTime(time) + minutes);

int _minutesFromTime(String time) {
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(time);
  if (match == null) throw FormatException('Invalid time: $time');
  final hours = int.parse(match.group(1)!);
  final minutes = int.parse(match.group(2)!);
  if (hours > 23 || minutes > 59) throw FormatException('Invalid time: $time');
  return hours * 60 + minutes;
}

String _timeFromMinutes(int totalMinutes) {
  final normalized = totalMinutes % (24 * 60);
  final hours = normalized ~/ 60;
  final minutes = normalized % 60;
  return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
}
