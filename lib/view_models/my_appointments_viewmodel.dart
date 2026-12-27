import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/appointment_model.dart';
import '../data/repositories/appointment_repository.dart';

class MyAppointmentsViewModel extends ChangeNotifier {
  MyAppointmentsViewModel({
    required AppointmentRepository repository,
    required String uid,
  })  : _repository = repository,
        _uid = uid;

  final AppointmentRepository _repository;
  final String _uid;
  StreamSubscription<List<AppointmentModel>>? _subscription;

  List<AppointmentModel> appointments = const [];
  bool isLoading = true;
  String? error;

  void load() {
    _subscription?.cancel();
    _subscription = _repository.watchMyAppointments(_uid).listen(
      (value) {
        appointments = value;
        isLoading = false;
        error = null;
        notifyListeners();
      },
      onError: (Object exception) {
        isLoading = false;
        error = exception.toString();
        notifyListeners();
      },
    );
  }

  Future<bool> cancel(AppointmentModel appointment) async {
    try {
      await _repository.cancelByCustomer(appointment);
      return true;
    } catch (exception) {
      error = exception.toString();
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
