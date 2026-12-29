import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/barber_model.dart';
import '../../models/hairstyle_model.dart';
import '../../models/product_model.dart';
import '../../models/service_model.dart';
import '../../models/shop_info_model.dart';
import '../../models/time_slot_model.dart';
import '../salon_repository.dart';

class FirebaseSalonRepository extends SalonRepository {
  FirebaseSalonRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _services =>
      _firestore.collection('services');
  CollectionReference<Map<String, dynamic>> get _products =>
      _firestore.collection('products');
  CollectionReference<Map<String, dynamic>> get _hairstyles =>
      _firestore.collection('hairstyles');
  CollectionReference<Map<String, dynamic>> get _barbers =>
      _firestore.collection('barbers');
  CollectionReference<Map<String, dynamic>> get _timeSlots =>
      _firestore.collection('timeSlots');

  @override
  Future<List<ServiceModel>> getServices() async {
    final snapshot = await _services.where('isActive', isEqualTo: true).get();
    return snapshot.docs
        .map((doc) => ServiceModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<List<ServiceModel>> getAllServices() async {
    final snapshot = await _services.get();
    return snapshot.docs
        .map((doc) => ServiceModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> saveService(ServiceModel service) async {
    await _services.doc(service.id).set(service.toMap());
    notifyListeners();
  }

  @override
  Future<void> deleteService(String id) async {
    await _services.doc(id).delete();
    notifyListeners();
  }

  @override
  Future<List<ProductModel>> getProducts() async {
    final snapshot = await _products.where('isActive', isEqualTo: true).get();
    return snapshot.docs
        .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<List<ProductModel>> getAllProducts() async {
    final snapshot = await _products.get();
    return snapshot.docs
        .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> saveProduct(ProductModel product) async {
    await _products.doc(product.id).set(product.toMap());
    notifyListeners();
  }

  @override
  Future<void> deleteProduct(String id) async {
    await _products.doc(id).delete();
    notifyListeners();
  }

  @override
  Future<List<HairstyleModel>> getHairstyles() async {
    final snapshot = await _hairstyles.get();
    return snapshot.docs
        .map((doc) => HairstyleModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> saveHairstyle(HairstyleModel hairstyle) async {
    await _hairstyles.doc(hairstyle.id).set(hairstyle.toMap());
    notifyListeners();
  }

  @override
  Future<void> deleteHairstyle(String id) async {
    await _hairstyles.doc(id).delete();
    notifyListeners();
  }

  @override
  Future<List<BarberModel>> getBarbers() async {
    final snapshot = await _barbers.where('isActive', isEqualTo: true).get();
    return snapshot.docs
        .map((doc) => BarberModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<List<BarberModel>> getAllBarbers() async {
    final snapshot = await _barbers.get();
    return snapshot.docs
        .map((doc) => BarberModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  @override
  Future<void> saveBarber(BarberModel barber) async {
    await _barbers.doc(barber.id).set(barber.toMap());
    notifyListeners();
  }

  @override
  Future<void> deleteBarber(String id) async {
    await _barbers.doc(id).delete();
    notifyListeners();
  }

  @override
  Future<ShopInfoModel> getShopInfo() async {
    final document = await _firestore.collection('shop').doc('info').get();
    if (!document.exists || document.data() == null) {
      return const ShopInfoModel(
        name: 'Sigma Barber',
        address: 'Đang cập nhật',
        hotline: 'Đang cập nhật',
      );
    }
    return ShopInfoModel.fromMap(document.data()!);
  }

  @override
  Future<List<String>> getHomeImages() async {
    final document =
        await _firestore.collection('shop').doc('homeImages').get();
    final data = document.data();
    if (data == null) return const [];
    final raw = data['images'];
    if (raw is! List) return const [];
    return raw
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> saveHomeImages(List<String> images) async {
    await _firestore.collection('shop').doc('homeImages').set({
      'images': images,
    });
    notifyListeners();
  }

  @override
  Future<List<TimeSlotModel>> getTimeSlots() async {
    final snapshot = await _timeSlots.get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return TimeSlotModel(
        id: doc.id,
        time: data['time']?.toString() ?? '',
        period: data['period']?.toString() ?? '',
      );
    }).toList();
  }
}
