class TimeSlotModel {
  const TimeSlotModel({required this.id, required this.time, this.period = ''});
  final String id;
  final String time;
  final String period;

  factory TimeSlotModel.fromMap(Map<String, dynamic> map) => TimeSlotModel(
        id: map['id'] as String? ?? map['time'] as String? ?? '',
        time: map['time'] as String? ?? '',
        period: map['period'] as String? ?? '',
      );
}
