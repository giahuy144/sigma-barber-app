// TODO (TV1): Model Barber (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, name, avatarUrl, isActive.
class BarberModel {
  final String id, name, avatarUrl;
  final bool isActive;

  const BarberModel(
      {required this.id,
      required this.name,
      this.avatarUrl = '',
      this.isActive = true});

  factory BarberModel.fromMap(String id, Map<String, dynamic> m) => BarberModel(
        id: id,
        name: m['name'] ?? '',
        avatarUrl: m['avatarUrl'] ?? '',
        isActive: m['isActive'] ?? true,
      );

  Map<String, dynamic> toMap() =>
      {'name': name, 'avatarUrl': avatarUrl, 'isActive': isActive};
}
