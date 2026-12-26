/// Sản phẩm chăm sóc tóc / tạo kiểu bán tại tiệm.
///
/// Figma chưa có frame riêng cho Sản phẩm nên model được thiết kế cùng phong
/// cách với [ServiceModel] để tái sử dụng biểu mẫu quản trị.
class ProductModel {
  final String id;
  final String name;
  final String description;
  final String category;
  final int price;
  final String imageUrl;
  final bool isActive;

  const ProductModel({
    required this.id,
    required this.name,
    this.description = '',
    this.category = 'Chăm sóc tóc',
    required this.price,
    this.imageUrl = '',
    this.isActive = true,
  });

  factory ProductModel.fromMap(String id, Map<String, dynamic> m) =>
      ProductModel(
        id: id,
        name: (m['name'] ?? '').toString(),
        description: (m['description'] ?? '').toString(),
        category: (m['category'] ?? 'Chăm sóc tóc').toString(),
        price: (m['price'] ?? 0) as int,
        imageUrl: (m['imageUrl'] ?? '').toString(),
        isActive: m['isActive'] ?? true,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'category': category,
        'price': price,
        'imageUrl': imageUrl,
        'isActive': isActive,
      };

  ProductModel copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    int? price,
    String? imageUrl,
    bool? isActive,
  }) =>
      ProductModel(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        category: category ?? this.category,
        price: price ?? this.price,
        imageUrl: imageUrl ?? this.imageUrl,
        isActive: isActive ?? this.isActive,
      );
}
