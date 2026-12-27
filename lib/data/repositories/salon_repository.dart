// TODO (TV2): Giao tiếp trực tiếp với Firebase - getServices, getHairstyles, getBarbers, getShopInfo.
import 'package:flutter/foundation.dart';

import '../models/barber_model.dart';
import '../models/hairstyle_model.dart';
import '../models/product_model.dart';
import '../models/service_model.dart';
import '../models/shop_info_model.dart';
import '../models/time_slot_model.dart';

/// Chữ ký dữ liệu: TV2.
///
/// Là [ChangeNotifier] để các màn hình khách tự làm mới khi quản trị viên
/// thêm/sửa/xoá dịch vụ hoặc sản phẩm (bản mock phát thông báo thay đổi).
abstract class SalonRepository extends ChangeNotifier {
  Future<List<ServiceModel>> getServices();
  Future<List<ServiceModel>> getAllServices();
  Future<void> saveService(ServiceModel service);
  Future<void> deleteService(String id);
  Future<List<ProductModel>> getProducts();
  Future<List<ProductModel>> getAllProducts();
  Future<void> saveProduct(ProductModel product);
  Future<void> deleteProduct(String id);
  Future<List<HairstyleModel>> getHairstyles();
  Future<void> saveHairstyle(HairstyleModel hairstyle);
  Future<void> deleteHairstyle(String id);
  Future<List<BarberModel>> getBarbers();
  Future<List<BarberModel>> getAllBarbers();
  Future<void> saveBarber(BarberModel barber);
  Future<void> deleteBarber(String id);
  Future<ShopInfoModel> getShopInfo();
  Future<List<String>> getHomeImages();
  Future<void> saveHomeImages(List<String> images);
  Future<List<TimeSlotModel>> getTimeSlots();
}
