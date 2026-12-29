import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/repositories/chat_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../booking/booking_screen.dart';

class ChatSupportScreen extends StatelessWidget {
  const ChatSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthViewModel>().user;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Vui lòng đăng nhập để nhắn tin tư vấn.')),
      );
    }
    return ChatConversationScreen(
      customerId: user.uid,
      customerName: user.fullName,
    );
  }
}

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    this.isAdmin = false,
  });

  final String customerId;
  final String customerName;
  final bool isAdmin;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final _messageController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.isAdmin ? widget.customerName : 'Chat tư vấn'),
        ),
        body: Column(
          children: [
            if (!widget.isAdmin)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: AppColors.surfaceSoft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hỏi thợ về nhuộm/tẩy tóc ngay tại đây. Khi đã tư vấn xong, bạn có thể gửi yêu cầu đặt lịch; thợ sẽ báo giá và thời lượng để bạn duyệt trước khi giữ giờ.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const BookingScreen(
                            preselectedServiceId: AppConstants.dyeServiceId,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.event_available),
                      label: const Text('Đặt lịch nhuộm/tẩy'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: StreamBuilder<List<ChatMessageModel>>(
                stream: context
                    .read<ChatRepository>()
                    .watchMessages(widget.customerId),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Không thể tải tin nhắn: ${snapshot.error}'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final messages = snapshot.data!;
                  if (messages.isEmpty) {
                    return const Center(
                      child: Text('Gửi tin nhắn để bắt đầu tư vấn với thợ.'),
                    );
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => _MessageBubble(
                      message: messages[messages.length - index - 1],
                      isOwn:
                          messages[messages.length - index - 1].isFromAdmin ==
                              widget.isAdmin,
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Nhập tin nhắn...',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _isSending ? null : _send,
                      icon: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final repository = context.read<ChatRepository>();
      if (widget.isAdmin) {
        final admin = context.read<AuthViewModel>().user;
        if (admin == null) throw StateError('Phiên admin đã hết hạn.');
        await repository.sendAdminReply(
          customerId: widget.customerId,
          customerName: widget.customerName,
          adminId: admin.uid,
          adminName: admin.fullName,
          text: text,
        );
      } else {
        final customer = context.read<AuthViewModel>().user;
        if (customer == null) throw StateError('Vui lòng đăng nhập lại.');
        await repository.sendCustomerMessage(
          customerId: customer.uid,
          customerName: customer.fullName,
          text: text,
        );
      }
      _messageController.clear();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isOwn});

  final ChatMessageModel message;
  final bool isOwn;

  @override
  Widget build(BuildContext context) => Align(
        alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isOwn ? AppColors.ink : AppColors.surfaceSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isOwn)
                Text(
                  message.senderName,
                  style: TextStyle(
                    color: isOwn ? Colors.white70 : AppColors.goldDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              Text(
                message.text,
                style: TextStyle(color: isOwn ? Colors.white : AppColors.text),
              ),
              const SizedBox(height: 3),
              Text(
                DateFormat('HH:mm').format(message.createdAt),
                style: TextStyle(
                  color: isOwn ? Colors.white60 : AppColors.textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      );
}
