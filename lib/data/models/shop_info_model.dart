// TODO (TV1): Model ShopInfo (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: name, address, hotline, openTime, closeTime, closedDates.
class ShopInfoModel {
  final String name, address, hotline, openTime, closeTime;
  final String heroImageUrl;
  final List<String> closedDates; // 'yyyy-MM-dd'

  const ShopInfoModel({
    required this.name,
    required this.address,
    required this.hotline,
    this.openTime = '09:00',
    this.closeTime = '19:00',
    this.closedDates = const [],
    this.heroImageUrl = '',
  });

  factory ShopInfoModel.fromMap(Map<String, dynamic> m) => ShopInfoModel(
        name: m['name'] ?? '',
        address: m['address'] ?? '',
        hotline: m['hotline'] ?? '',
        openTime: m['openTime'] ?? '09:00',
        closeTime: m['closeTime'] ?? '19:00',
        closedDates: List<String>.from(m['closedDates'] ?? const []),
        heroImageUrl: m['heroImageUrl'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'hotline': hotline,
        'openTime': openTime,
        'closeTime': closeTime,
        'closedDates': closedDates,
        'heroImageUrl': heroImageUrl,
      };
}
