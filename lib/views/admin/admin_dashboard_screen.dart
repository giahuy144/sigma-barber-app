import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/format_utils.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../view_models/auth_viewmodel.dart';
import '../auth/login_screen.dart';
import '../chat/chat_screen.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Quản lý tư vấn'),
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.chat_bubble_outline), text: 'Tin nhắn'),
                Tab(icon: Icon(Icons.content_cut), text: 'Yêu cầu nhuộm/tẩy'),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Đăng xuất',
                onPressed: () async {
                  await context.read<AuthViewModel>().signOut();
                  if (!context.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const LoginScreen(),
                    ),
                    (_) => false,
                  );
                },
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: const TabBarView(
            children: [
              _ChatInbox(),
              _DyeQuoteInbox(),
            ],
          ),
        ),
      );
}

class _ChatInbox extends StatelessWidget {
  const _ChatInbox();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ChatThreadModel>>(
        stream: context.read<ChatRepository>().watchThreads(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Không thể tải hội thoại: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final threads = snapshot.data!;
          if (threads.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.forum_outlined, size: 56, color: AppColors.gold),
                  SizedBox(height: 10),
                  Text('Chưa có tin nhắn tư vấn.'),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: threads.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final thread = threads[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(
                    thread.customerName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    thread.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ChatConversationScreen(
                        customerId: thread.customerId,
                        customerName: thread.customerName,
                        isAdmin: true,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
}

class _DyeQuoteInbox extends StatelessWidget {
  const _DyeQuoteInbox();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<AppointmentModel>>(
        stream:
            context.read<AppointmentRepository>().watchAll('awaiting_quote'),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Không thể tải yêu cầu: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final requests = snapshot.data!;
          if (requests.isEmpty) {
            return const Center(child: Text('Chưa có yêu cầu nhuộm/tẩy.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: requests.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final request = requests[index];
              return Card(
                child: ListTile(
                  title: Text(
                    '${request.customerName} · ${request.bookingCode}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${request.date} · giờ mong muốn ${request.timeSlot}\n'
                    '${request.customerNote.isEmpty ? 'Chưa có ghi chú tình trạng tóc.' : request.customerNote}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showQuoteDialog(context, request),
                ),
              );
            },
          );
        },
      );

  Future<void> _showQuoteDialog(
    BuildContext context,
    AppointmentModel request,
  ) async {
    final passesController = TextEditingController(text: '0');
    final priceController = TextEditingController();
    final durationController = TextEditingController();
    final notesController = TextEditingController();
    try {
      final submit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Báo giá nhuộm/tẩy'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    'Khách mong muốn: ${request.date} lúc ${request.timeSlot}'),
                const SizedBox(height: 12),
                TextField(
                  controller: passesController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số lần tẩy (0 nếu không tẩy)',
                  ),
                ),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Giá dự kiến (đồng)'),
                ),
                TextField(
                  controller: durationController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Thời lượng (phút)',
                  ),
                ),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú tư vấn (không bắt buộc)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gửi báo giá'),
            ),
          ],
        ),
      );
      if (submit != true || !context.mounted) return;

      final passes = int.tryParse(passesController.text);
      final price = int.tryParse(priceController.text);
      final duration = int.tryParse(durationController.text);
      if (passes == null ||
          passes < 0 ||
          price == null ||
          price <= 0 ||
          duration == null ||
          duration <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Vui lòng nhập số lần tẩy, giá và thời lượng hợp lệ.'),
          ),
        );
        return;
      }

      await context.read<AppointmentRepository>().offerDyeQuote(
            request.id,
            bleachPasses: passes,
            totalPrice: price,
            durationMinutes: duration,
            notes: notesController.text,
          );
      final admin = context.read<AuthViewModel>().user;
      if (admin == null) throw StateError('Phiên admin đã hết hạn.');
      await context.read<ChatRepository>().sendAdminReply(
            customerId: request.userId,
            customerName: request.customerName,
            adminId: admin.uid,
            adminName: admin.fullName,
            text: 'Báo giá nhuộm/tẩy: $passes lần tẩy, '
                '${formatVnd(price)}, $duration phút. '
                '${notesController.text.trim()}'
                ' Vào mục Lịch hẹn để xem và xác nhận nếu bạn đồng ý.',
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi báo giá cho khách.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      passesController.dispose();
      priceController.dispose();
      durationController.dispose();
      notesController.dispose();
    }
  }
}
