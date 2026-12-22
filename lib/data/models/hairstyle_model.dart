// TODO (TV1): Model Hairstyle (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: id, name, imageUrl, tag, description, isActive.
class HairstyleModel {
  final String id, name, imageUrl, tag, description;
  final bool isActive;

  const HairstyleModel({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.tag,
    required this.description,
    this.isActive = true,
  });

  factory HairstyleModel.fromMap(String id, Map<String, dynamic> m) =>
      HairstyleModel(
        id: id,
        name: m['name'] ?? '',
        imageUrl: m['imageUrl'] ?? '',
        tag: m['tag'] ?? '',
        description: m['description'] ?? '',
        isActive: m['isActive'] ?? true,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'imageUrl': imageUrl,
        'tag': tag,
        'description': description,
        'isActive': isActive,
      };
}
