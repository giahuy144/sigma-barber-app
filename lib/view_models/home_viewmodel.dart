import 'package:flutter/foundation.dart';

import '../data/models/hairstyle_model.dart';
import '../data/models/service_model.dart';
import '../data/models/shop_info_model.dart';
import '../data/repositories/salon_repository.dart';

/// ViewModel cho Trang chủ: giới thiệu tiệm, kiểu tóc, gói dịch vụ & tìm kiếm.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._salon) {
    _salon.addListener(_onSalonChanged);
  }

  final SalonRepository _salon;

  bool isLoading = false;
  String? errorMessage;
  ShopInfoModel? shopInfo;
  List<HairstyleModel> hairstyles = const [];
  List<ServiceModel> services = const [];
  List<String> homeImages = const [];
  String searchQuery = '';
  bool _disposed = false;
  bool _loading = false;
  bool _reloadRequested = false;

  /// Tự động tải lại dữ liệu khi quản trị viên cập nhật ảnh/dịch vụ/kiểu tóc...
  void _onSalonChanged() {
    if (_disposed) return;
    loadHomeData();
  }

  /// Danh sách dịch vụ sau khi lọc theo [searchQuery] (không phân biệt hoa/thường).
  List<ServiceModel> get filteredServices {
    final keyword = searchQuery.trim().toLowerCase();
    if (keyword.isEmpty) return services;
    return services
        .where((service) =>
            service.name.toLowerCase().contains(keyword) ||
            service.description.toLowerCase().contains(keyword) ||
            service.category.toLowerCase().contains(keyword))
        .toList();
  }

  /// Tải song song thông tin tiệm, danh sách kiểu tóc, gói dịch vụ và ảnh banner.
  Future<void> loadHomeData() async {
    if (_disposed) return;
    if (_loading) {
      _reloadRequested = true;
      return;
    }
    _loading = true;
    isLoading = true;
    errorMessage = null;
    _safeNotify();
    try {
      final results = await Future.wait<dynamic>([
        _salon.getShopInfo(),
        _salon.getHairstyles(),
        _salon.getServices(),
        _salon.getHomeImages(),
      ]);
      if (_disposed) return;
      shopInfo = results[0] as ShopInfoModel;
      hairstyles = results[1] as List<HairstyleModel>;
      services = results[2] as List<ServiceModel>;
      homeImages = results[3] as List<String>;
    } catch (exception) {
      if (_disposed) return;
      errorMessage = exception.toString().replaceFirst('Exception: ', '');
    } finally {
      _loading = false;
      if (!_disposed) {
        isLoading = false;
        _safeNotify();
        if (_reloadRequested) {
          _reloadRequested = false;
          loadHomeData();
        }
      }
    }
  }

  /// Cập nhật từ khóa tìm kiếm để lọc dịch vụ theo thời gian thực.
  void setSearchQuery(String query) {
    if (searchQuery == query) return;
    searchQuery = query;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _salon.removeListener(_onSalonChanged);
    super.dispose();
  }
}
