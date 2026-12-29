// TODO (TV1): Model Service (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, name, price, durationMinutes, imageUrl, description, isActive.
class ServiceModel {
  final String id, name, imageUrl, description, category;
  final int price, durationMinutes;
  final bool isActive, requiresConsultation;

  const ServiceModel({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMinutes,
    this.imageUrl = '',
    this.description = '',
    this.category = 'Cắt',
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
        category: m['category'] ?? 'Cắt',
        isActive: m['isActive'] ?? true,
        requiresConsultation: m['requiresConsultation'] ?? false,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'price': price,
        'durationMinutes': durationMinutes,
        'imageUrl': imageUrl,
        'description': description,
        'category': category,
        'isActive': isActive,
        'requiresConsultation': requiresConsultation,
      };

  ServiceModel copyWith({
    String? id,
    String? name,
    int? price,
    int? durationMinutes,
    String? imageUrl,
    String? description,
    String? category,
    bool? isActive,
  }) =>
      ServiceModel(
        id: id ?? this.id,
        name: name ?? this.name,
        price: price ?? this.price,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        imageUrl: imageUrl ?? this.imageUrl,
        description: description ?? this.description,
        category: category ?? this.category,
        isActive: isActive ?? this.isActive,
      );
}
