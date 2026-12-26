import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/appointment_model.dart';
import '../data/repositories/appointment_repository.dart';

/// ViewModel cho màn "Lịch hẹn của tôi".
class MyAppointmentsViewModel extends ChangeNotifier {
  MyAppointmentsViewModel(this._repository);

  final AppointmentRepository _repository;
  StreamSubscription<List<AppointmentModel>>? _subscription;
  List<AppointmentModel> appointments = const [];
  bool isLoading = false;
  String? error;

  void watch(String uid) {
    isLoading = true;
    error = null;
    notifyListeners();
    _subscription?.cancel();
    _subscription = _repository.watchMyAppointments(uid).listen(
      (items) {
        appointments = items;
        isLoading = false;
        error = null;
        notifyListeners();
      },
      onError: (Object exception) {
        error = exception.toString().replaceFirst('Exception: ', '');
        isLoading = false;
        notifyListeners();
      },
    );
  }

  Future<void> cancel(AppointmentModel appointment) =>
      _repository.cancelByCustomer(appointment);

  Future<void> reschedule(
          AppointmentModel appointment, String date, String time) =>
      _repository.reschedule(appointment, date, time);

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
