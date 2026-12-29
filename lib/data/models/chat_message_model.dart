class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.isFromAdmin,
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String senderId;
  final String senderName;
  final String text;
  final bool isFromAdmin;
  final DateTime createdAt;
}

class ChatThreadModel {
  const ChatThreadModel({
    required this.customerId,
    required this.customerName,
    required this.lastMessage,
    required this.updatedAt,
  });

  final String customerId;
  final String customerName;
  final String lastMessage;
  final DateTime updatedAt;
}
