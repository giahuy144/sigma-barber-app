import 'package:flutter/foundation.dart';

import '../data/models/service_model.dart';
import '../data/repositories/salon_repository.dart';

class AdminViewModel extends ChangeNotifier {
  AdminViewModel(this._repository);
  final SalonRepository _repository;
  List<ServiceModel> services = const [];
  bool isLoading = false;
  String? error;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      services = await _repository.getAllServices();
    } catch (exception) {
      error = exception.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> save(ServiceModel service) async {
    await _repository.saveService(service);
    await load();
  }

  Future<void> remove(ServiceModel service) async {
    await _repository.deleteService(service.id);
    await load();
  }

  Future<void> toggle(ServiceModel service) =>
      save(service.copyWith(isActive: !service.isActive));
}
