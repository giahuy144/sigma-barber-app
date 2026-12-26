import 'package:flutter/foundation.dart';

import '../data/models/hairstyle_model.dart';
import '../data/models/service_model.dart';
import '../data/models/shop_info_model.dart';
import '../data/repositories/salon_repository.dart';

/// ViewModel cho Trang chủ: giới thiệu tiệm, kiểu tóc, gói dịch vụ & tìm kiếm.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._salon);

  final SalonRepository _salon;

  ShopInfoModel? shopInfo;
  List<HairstyleModel> hairstyles = const [];
  List<ServiceModel> services = const [];
  bool isLoading = false;
  String? error;
  String query = '';

  /// Danh sách dịch vụ sau khi lọc theo [query].
  List<ServiceModel> get filteredServices {
    final keyword = query.trim().toLowerCase();
    if (keyword.isEmpty) return services;
    return services
        .where((service) =>
            service.name.toLowerCase().contains(keyword) ||
            service.description.toLowerCase().contains(keyword) ||
            service.category.toLowerCase().contains(keyword))
        .toList();
  }

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _salon.getShopInfo(),
        _salon.getHairstyles(),
        _salon.getServices(),
      ]);
      shopInfo = results[0] as ShopInfoModel;
      hairstyles = results[1] as List<HairstyleModel>;
      services = results[2] as List<ServiceModel>;
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void setQuery(String value) {
    if (query == value) return;
    query = value;
    notifyListeners();
  }
}
