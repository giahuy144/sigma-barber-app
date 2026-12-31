import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/format_utils.dart';
import '../data/models/appointment_model.dart';
import '../data/models/product_model.dart';
import '../data/models/service_model.dart';
import '../data/repositories/appointment_repository.dart';
import '../data/repositories/salon_repository.dart';

/// 4 nhóm lọc trạng thái trên màn Quản trị.
///
/// Đơn `awaiting_payment` (đang giữ chỗ, chưa xác nhận chuyển khoản) cố tình
/// không thuộc nhóm nào và không bao giờ hiển thị ở màn Admin.
enum AdminStatusFilter {
  pending('Chờ xác nhận', ['pending']),
  confirmed('Đã xác nhận', ['confirmed']),
  completed('Hoàn thành', ['completed']),
  cancelledOrNoShow('Đã hủy & Vắng', ['cancelled', 'no_show']);

  const AdminStatusFilter(this.label, this.statuses);

  final String label;
  final List<String> statuses;

  static AdminStatusFilter? containing(String status) {
    for (final filter in values) {
      if (filter.statuses.contains(status)) return filter;
    }
    return null;
  }
}

/// Khoảng thời gian thống kê doanh thu.
enum RevenuePeriod {
  today('Hôm nay'),
  last7Days('7 ngày'),
  thisMonth('Tháng này');

  const RevenuePeriod(this.label);

  final String label;
}

/// ViewModel cho màn Quản trị (TV4): quản lý lịch hẹn theo trạng thái, tìm
/// kiếm theo mã đặt lịch, thống kê doanh thu và các thao tác xử lý đơn.
class AdminViewModel extends ChangeNotifier {
  /// Khởi tạo với [AppointmentRepository] cho nghiệp vụ quản trị.
  ///
  /// Vẫn chấp nhận [SalonRepository] để giữ tương thích với màn hình cũ
  /// (`PricingManagementScreen` không còn nằm trong luồng chính V6 nhưng vẫn
  /// tồn tại trong mã nguồn).
  AdminViewModel(Object repository)
      : _appointments = repository is AppointmentRepository ? repository : null,
        _salon = repository is SalonRepository ? repository : null;

  final AppointmentRepository? _appointments;
  final SalonRepository? _salon;

  /// Các trạng thái được theo dõi (không gồm `awaiting_payment`).
  static const List<String> watchedStatuses = [
    'pending',
    'confirmed',
    'completed',
    'cancelled',
    'no_show',
  ];

  final Map<String, List<AppointmentModel>> _byStatus = {};
  final Map<String, StreamSubscription<List<AppointmentModel>>> _subscriptions =
      {};
  bool _started = false;

  // --- Danh sách lịch hẹn ---------------------------------------------------
  List<AppointmentModel> appointments = const [];
  AdminStatusFilter statusFilter = AdminStatusFilter.pending;
  String searchQuery = '';
  bool isLoading = false;
  String? error;

  /// Lỗi phát sinh từ stream danh sách lịch hẹn (tách khỏi lỗi thao tác).
  String? listError;

  // --- Trạng thái thao tác --------------------------------------------------
  String? busyAppointmentId;
  String? busyAction;

  // --- Doanh thu ------------------------------------------------------------
  RevenuePeriod revenuePeriod = RevenuePeriod.today;
  int revenue = 0;
  bool isRevenueLoading = false;
  String? revenueError;
  int _revenueRequestId = 0;

  // --- Dữ liệu bảng giá & sản phẩm (PricingManagementScreen / Products) ----
  List<ServiceModel> services = const [];
  List<ProductModel> products = const [];

  bool get isReady => _appointments != null;

  bool get hasSearch => searchQuery.trim().isNotEmpty;

  /// Danh sách đơn sau khi lọc theo nhóm trạng thái và mã đặt lịch.
  ///
  /// Khi đang tìm kiếm theo mã (kể cả một phần), bỏ qua nhóm trạng thái để
  /// đơn khớp luôn hiển thị dù thuộc nhóm nào.
  List<AppointmentModel> get visibleAppointments {
    final keyword = searchQuery.trim().toUpperCase();
    return appointments.where((item) {
      if (item.status == 'awaiting_payment') return false;
      if (keyword.isEmpty) {
        return statusFilter.statuses.contains(item.status);
      }
      return item.bookingCode.toUpperCase().contains(keyword);
    }).toList(growable: false);
  }

  int countFor(AdminStatusFilter filter) => appointments
      .where((item) => filter.statuses.contains(item.status))
      .length;

  bool isBusy(String appointmentId) => busyAppointmentId == appointmentId;

  // ---------------------------------------------------------------------------
  // Khởi động & theo dõi dữ liệu
  // ---------------------------------------------------------------------------

  /// Bắt đầu lắng nghe 5 trạng thái và tải doanh thu của kỳ hiện tại.
  void start() {
    final repo = _appointments;
    if (repo == null) {
      error = 'Chưa cấu hình bộ lưu trữ lịch hẹn.';
      notifyListeners();
      return;
    }
    if (_started) return;
    _started = true;
    isLoading = true;
    error = null;
    listError = null;
    _byStatus.clear();
    for (final status in watchedStatuses) {
      _subscriptions[status]?.cancel();
      _subscriptions[status] = repo.watchAll(status).listen(
        (items) {
          _byStatus[status] = items
              .where((item) => item.status != 'awaiting_payment')
              .toList(growable: false);
          _rebuildAppointments();
          isLoading = false;
          notifyListeners();
        },
        onError: (Object exception) {
          final message = _cleanError(exception);
          listError = message;
          error = message;
          isLoading = false;
          notifyListeners();
        },
      );
    }
    loadRevenue();
  }

  /// Khởi động lại các stream (dùng khi thử lại sau lỗi).
  void retry() {
    _cancelSubscriptions();
    _started = false;
    start();
  }

  /// Làm mới danh sách và doanh thu (kéo để làm mới).
  Future<void> refresh() async {
    retry();
    await loadRevenue();
  }

  void _rebuildAppointments() {
    final merged = <String, AppointmentModel>{};
    for (final items in _byStatus.values) {
      for (final item in items) {
        if (item.status == 'awaiting_payment') continue;
        final key = item.id.isNotEmpty ? item.id : item.bookingCode;
        merged[key] = item;
      }
    }
    final list = merged.values.toList();
    list.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byTime = a.timeSlot.compareTo(b.timeSlot);
      if (byTime != 0) return byTime;
      return a.bookingCode.compareTo(b.bookingCode);
    });
    appointments = List.unmodifiable(list);
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions.values) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  // ---------------------------------------------------------------------------
  // Bộ lọc & tìm kiếm
  // ---------------------------------------------------------------------------

  void setStatusFilter(AdminStatusFilter filter) {
    if (statusFilter == filter) return;
    statusFilter = filter;
    notifyListeners();
  }

  /// Cập nhật từ khóa tìm kiếm theo `bookingCode`.
  ///
  /// Nếu từ khóa khớp chính xác mã của một đơn, tự chuyển sang nhóm trạng thái
  /// chứa đơn đó để đơn luôn hiển thị (hữu ích khi quét QR check-in).
  void setSearchQuery(String value) {
    final trimmed = value.trim();
    if (searchQuery == trimmed) return;
    searchQuery = trimmed;
    final keyword = trimmed.toUpperCase();
    if (keyword.isNotEmpty) {
      for (final item in appointments) {
        if (item.bookingCode.toUpperCase() == keyword) {
          final group = AdminStatusFilter.containing(item.status);
          if (group != null) statusFilter = group;
          break;
        }
      }
    }
    notifyListeners();
  }

  void clearSearch() {
    if (searchQuery.isEmpty) return;
    searchQuery = '';
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Doanh thu
  // ---------------------------------------------------------------------------

  /// Khoảng ngày `[from, to]` (tính cả hai đầu) theo [period].
  static ({DateTime from, DateTime to}) dateRangeFor(
    RevenuePeriod period, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    switch (period) {
      case RevenuePeriod.today:
        return (from: today, to: today);
      case RevenuePeriod.last7Days:
        return (
          from: DateTime(today.year, today.month, today.day - 6),
          to: today,
        );
      case RevenuePeriod.thisMonth:
        return (
          from: DateTime(today.year, today.month, 1),
          to: DateTime(today.year, today.month + 1, 0),
        );
    }
  }

  ({DateTime from, DateTime to}) get revenueRange =>
      dateRangeFor(revenuePeriod);

  Future<void> setRevenuePeriod(RevenuePeriod period) async {
    if (revenuePeriod != period) {
      revenuePeriod = period;
      notifyListeners();
    }
    await loadRevenue();
  }

  Future<void> loadRevenue() async {
    final repo = _appointments;
    if (repo == null) {
      revenueError = 'Chưa cấu hình bộ lưu trữ lịch hẹn.';
      notifyListeners();
      return;
    }
    final requestId = ++_revenueRequestId;
    final range = revenueRange;
    isRevenueLoading = true;
    revenueError = null;
    notifyListeners();
    try {
      final total = await repo.getRevenue(
        formatDateKey(range.from),
        formatDateKey(range.to),
      );
      if (requestId != _revenueRequestId) return;
      revenue = total;
    } catch (exception) {
      if (requestId != _revenueRequestId) return;
      revenueError = _cleanError(exception);
    } finally {
      if (requestId == _revenueRequestId) {
        isRevenueLoading = false;
        notifyListeners();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Thao tác xử lý đơn
  // ---------------------------------------------------------------------------

  Future<bool> confirm(String id) =>
      _runAction(id, 'confirm', (repo) => repo.confirm(id));

  Future<bool> reject(String id, String reason) {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      error = 'Vui lòng nhập lý do từ chối.';
      notifyListeners();
      return Future.value(false);
    }
    return _runAction(id, 'reject', (repo) => repo.reject(id, trimmed));
  }

  Future<bool> complete(String id) =>
      _runAction(id, 'complete', (repo) => repo.complete(id));

  Future<bool> markNoShow(String id) =>
      _runAction(id, 'noShow', (repo) => repo.markNoShow(id));

  Future<bool> markRefunded(String id) =>
      _runAction(id, 'refund', (repo) => repo.markRefunded(id));

  Future<bool> _runAction(
    String id,
    String action,
    Future<void> Function(AppointmentRepository repo) run,
  ) async {
    final repo = _appointments;
    if (repo == null) {
      error = 'Chưa cấu hình bộ lưu trữ lịch hẹn.';
      notifyListeners();
      return false;
    }
    if (busyAppointmentId != null) return false;
    busyAppointmentId = id;
    busyAction = action;
    error = null;
    notifyListeners();
    try {
      await run(repo);
      return true;
    } catch (exception) {
      error = _cleanError(exception);
      return false;
    } finally {
      busyAppointmentId = null;
      busyAction = null;
      notifyListeners();
      // Hoàn thành / hủy / vắng có thể làm thay đổi doanh thu.
      await loadRevenue();
    }
  }

  String _cleanError(Object exception) =>
      exception.toString().replaceFirst('Exception: ', '');

  // ---------------------------------------------------------------------------
  // Quản trị lịch hẹn: thêm / sửa / xoá
  // ---------------------------------------------------------------------------

  /// Lưu lịch hẹn do quản trị viên tạo hoặc chỉnh sửa.
  Future<bool> saveAppointment(AppointmentModel appointment) async {
    final repo = _appointments;
    if (repo == null) {
      error = 'Chưa cấu hình bộ lưu trữ lịch hẹn.';
      notifyListeners();
      return false;
    }
    error = null;
    notifyListeners();
    try {
      await repo.saveAppointment(appointment);
      await loadRevenue();
      return true;
    } catch (exception) {
      error = _cleanError(exception);
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Xoá lịch hẹn (đã hỏi xác nhận ở màn hình).
  Future<bool> deleteAppointment(String id) async {
    final repo = _appointments;
    if (repo == null) {
      error = 'Chưa cấu hình bộ lưu trữ lịch hẹn.';
      notifyListeners();
      return false;
    }
    error = null;
    busyAppointmentId = id;
    busyAction = 'delete';
    notifyListeners();
    try {
      await repo.deleteAppointment(id);
      return true;
    } catch (exception) {
      error = _cleanError(exception);
      return false;
    } finally {
      busyAppointmentId = null;
      busyAction = null;
      notifyListeners();
      await loadRevenue();
    }
  }

  // ---------------------------------------------------------------------------
  // Quản trị bảng giá & sản phẩm
  // ---------------------------------------------------------------------------

  Future<void> load() async {
    final salon = _salon;
    if (salon == null) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        salon.getAllServices(),
        salon.getAllProducts(),
      ]);
      services = results[0] as List<ServiceModel>;
      products = results[1] as List<ProductModel>;
    } catch (exception) {
      error = _cleanError(exception);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveProduct(ProductModel product) async {
    final salon = _salon;
    if (salon == null) return false;
    try {
      await salon.saveProduct(product);
      await load();
      return true;
    } catch (exception) {
      error = _cleanError(exception);
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeProduct(ProductModel product) async {
    final salon = _salon;
    if (salon == null) return false;
    try {
      await salon.deleteProduct(product.id);
      await load();
      return true;
    } catch (exception) {
      error = _cleanError(exception);
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleProduct(ProductModel product) =>
      saveProduct(product.copyWith(isActive: !product.isActive));

  Future<void> save(ServiceModel service) async {
    final salon = _salon;
    if (salon == null) return;
    await salon.saveService(service);
    await load();
  }

  Future<void> remove(ServiceModel service) async {
    final salon = _salon;
    if (salon == null) return;
    await salon.deleteService(service.id);
    await load();
  }

  Future<void> toggle(ServiceModel service) =>
      save(service.copyWith(isActive: !service.isActive));

  @override
  void dispose() {
    _cancelSubscriptions();
    super.dispose();
  }
}
