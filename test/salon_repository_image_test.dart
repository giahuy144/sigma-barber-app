import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saveHomeImages notifies listeners and updates heroImageUrl', () async {
    final repo = MockSalonRepository();
    var notified = 0;
    repo.addListener(() => notified++);

    const sample = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
    await repo.saveHomeImages([sample]);

    expect(notified, 1);
    expect(await repo.getHomeImages(), [sample]);
    final info = await repo.getShopInfo();
    expect(info.heroImageUrl, sample);
  });
}
