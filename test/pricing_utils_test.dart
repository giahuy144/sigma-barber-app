import 'package:flutter_test/flutter_test.dart';

import 'package:barber_shop_booking/core/utils/pricing_utils.dart';
import 'package:barber_shop_booking/data/models/service_model.dart';

void main() {
  const cut = ServiceModel(
    id: 'cut',
    name: 'Cắt tóc',
    price: 100000,
    durationMinutes: 45,
  );
  const wash = ServiceModel(
    id: 'wash',
    name: 'Gội đầu',
    price: 50000,
    durationMinutes: 30,
  );

  test('sums the selected service prices and durations', () {
    expect(calculateTotalPrice([cut, wash]), 150000);
    expect(calculateTotalDurationMinutes([cut, wash]), 75);
    expect(calculateTotalPrice([]), 0);
    expect(calculateTotalDurationMinutes([]), 0);
  });
}
