import 'package:flutter_test/flutter_test.dart';

import 'package:barber_shop_booking/data/repositories/mock/mock_repositories.dart';

void main() {
  test('customer consultation appears in admin inbox and accepts a reply',
      () async {
    final repository = MockChatRepository(MockStore());

    await repository.sendCustomerMessage(
      customerId: 'customer-1',
      customerName: 'Khách Demo',
      text: 'Tóc mình đã nhuộm đen, có thể tẩy để lên màu nâu không?',
    );

    final threads = await repository.watchThreads().first;
    expect(threads, hasLength(1));
    expect(threads.single.customerName, 'Khách Demo');
    expect(threads.single.lastMessage, contains('nhuộm đen'));

    await repository.sendAdminReply(
      customerId: 'customer-1',
      customerName: 'Khách Demo',
      adminId: 'admin',
      adminName: 'Thợ Nam',
      text: 'Thợ cần xem tình trạng tóc trực tiếp trước khi tư vấn số lần tẩy.',
    );

    final messages = await repository.watchMessages('customer-1').first;
    expect(messages, hasLength(2));
    expect(messages.last.isFromAdmin, isTrue);
    expect(messages.last.senderName, 'Thợ Nam');
  });

  test('rejects empty and oversized consultation messages', () async {
    final repository = MockChatRepository(MockStore());

    await expectLater(
      repository.sendCustomerMessage(
        customerId: 'customer-1',
        customerName: 'Khách Demo',
        text: '  ',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.sendCustomerMessage(
        customerId: 'customer-1',
        customerName: 'Khách Demo',
        text: 'x' * 2001,
      ),
      throwsArgumentError,
    );
  });
}
