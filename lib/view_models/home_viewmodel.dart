import 'package:flutter/foundation.dart';

import '../data/models/barber_model.dart';
import '../data/models/hairstyle_model.dart';
import '../data/models/service_model.dart';
import '../data/models/shop_info_model.dart';
import '../data/repositories/salon_repository.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._repository);

  final SalonRepository _repository;

  List<ServiceModel> services = const [];
  List<HairstyleModel> hairstyles = const [];
  List<BarberModel> barbers = const [];
  ShopInfoModel shopInfo = const ShopInfoModel(
    name: 'Sigma Barber',
    address: '123 Đường Thành Công, TP.HCM',
    hotline: '0900 000 000',
  );
  bool isLoading = false;
  String? error;
  String serviceSearch = '';

  List<ServiceModel> get filteredServices {
    final query = serviceSearch.trim().toLowerCase();
    if (query.isEmpty) return services;
    return services
        .where((service) =>
            service.name.toLowerCase().contains(query) ||
            service.description.toLowerCase().contains(query))
        .toList(growable: false);
  }

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.getServices(),
        _repository.getHairstyles(),
        _repository.getBarbers(),
        _repository.getShopInfo(),
      ]);
      services = (results[0] as List<ServiceModel>)
          .where((item) => item.isActive)
          .toList(growable: false);
      hairstyles = (results[1] as List<HairstyleModel>)
          .where((item) => item.isActive)
          .toList(growable: false);
      barbers = (results[2] as List<BarberModel>)
          .where((item) => item.isActive)
          .toList(growable: false);
      shopInfo = results[3] as ShopInfoModel;
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void searchServices(String value) {
    serviceSearch = value;
    notifyListeners();
  }
}
