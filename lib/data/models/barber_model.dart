// TODO (TV1): Model Barber (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, name, avatarUrl, isActive.
class BarberModel {
  final String id, name, avatarUrl, specialty, shift;
  final double rating;
  final bool isActive;

  const BarberModel(
      {required this.id,
      required this.name,
      this.avatarUrl = '',
      this.specialty = '',
      this.shift = '09:00 - 19:00',
      this.rating = 0,
      this.isActive = true});

  factory BarberModel.fromMap(String id, Map<String, dynamic> m) => BarberModel(
        id: id,
        name: m['name'] ?? '',
        avatarUrl: m['avatarUrl'] ?? '',
        specialty: m['specialty'] ?? '',
        shift: m['shift'] ?? '09:00 - 19:00',
        rating: (m['rating'] as num?)?.toDouble() ?? 0,
        isActive: m['isActive'] ?? true,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'avatarUrl': avatarUrl,
        'specialty': specialty,
        'shift': shift,
        'rating': rating,
        'isActive': isActive
      };
}
