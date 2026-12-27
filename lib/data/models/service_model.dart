// TODO (TV1): Model Service (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, name, price, durationMinutes, imageUrl, description, isActive.
class ServiceModel {
  final String id, name, imageUrl, description;
  final int price, durationMinutes;
  final bool isActive, requiresConsultation;

  const ServiceModel({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMinutes,
    this.imageUrl = '',
    this.description = '',
    this.isActive = true,
    this.requiresConsultation = false,
  });

  factory ServiceModel.fromMap(String id, Map<String, dynamic> m) =>
      ServiceModel(
        id: id,
        name: m['name'] ?? '',
        price: (m['price'] ?? 0) as int,
        durationMinutes: (m['durationMinutes'] ?? 60) as int,
        imageUrl: m['imageUrl'] ?? '',
        description: m['description'] ?? '',
        isActive: m['isActive'] ?? true,
        requiresConsultation: m['requiresConsultation'] ?? false,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'price': price,
        'durationMinutes': durationMinutes,
        'imageUrl': imageUrl,
        'description': description,
        'isActive': isActive,
        'requiresConsultation': requiresConsultation,
      };
}
