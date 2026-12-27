import '../../data/models/service_model.dart';

int calculateTotalPrice(Iterable<ServiceModel> services) =>
    services.fold(0, (total, service) => total + service.price);

int calculateTotalDurationMinutes(Iterable<ServiceModel> services) =>
    services.fold(0, (total, service) => total + service.durationMinutes);

DateTime parseAppointmentStart(String date, String timeSlot) =>
    DateTime.parse('${date}T$timeSlot:00');
