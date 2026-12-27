import '../models/chat_message_model.dart';

abstract class ChatRepository {
  Stream<List<ChatMessageModel>> watchMessages(String customerId);
  Stream<List<ChatThreadModel>> watchThreads();

  Future<void> sendCustomerMessage({
    required String customerId,
    required String customerName,
    required String text,
  });

  Future<void> sendAdminReply({
    required String customerId,
    required String customerName,
    required String adminId,
    required String adminName,
    required String text,
  });
}
