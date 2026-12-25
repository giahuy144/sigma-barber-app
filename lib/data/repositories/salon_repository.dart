// TODO (TV2): Giao tiếp trực tiếp với Firebase - getServices, getHairstyles, getBarbers, getShopInfo.
import '../models/barber_model.dart';
import '../models/hairstyle_model.dart';
import '../models/service_model.dart';
import '../models/shop_info_model.dart';
import '../models/time_slot_model.dart';

/// Chủ sở hữu: TV2.
abstract class SalonRepository {
  Future<List<ServiceModel>> getServices();
  Future<List<ServiceModel>> getAllServices();
  Future<void> saveService(ServiceModel service);
  Future<void> deleteService(String id);
  Future<List<HairstyleModel>> getHairstyles();
  Future<List<BarberModel>> getBarbers();
  Future<ShopInfoModel> getShopInfo();
  Future<List<TimeSlotModel>> getTimeSlots();
}
