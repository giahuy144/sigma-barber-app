import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/web_image_picker.dart';
import '../../data/repositories/salon_repository.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Trang quản trị ảnh trang chủ: xem, thêm, đổi, xoá, sắp xếp thứ tự.
class HomeImagesManagementScreen extends StatefulWidget {
  const HomeImagesManagementScreen({super.key});

  @override
  State<HomeImagesManagementScreen> createState() =>
      _HomeImagesManagementScreenState();
}

class _HomeImagesManagementScreenState
    extends State<HomeImagesManagementScreen> {
  SalonRepository? _salon;
  late Future<List<String>> _images;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _images = salon.getHomeImages();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _images = _salon!.getHomeImages());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    super.dispose();
  }

  Future<void> _addImage(List<String> current) async {
    try {
      final picked = await pickImageAsDataUrl();
      if (picked == null || !mounted) return;
      final next = [...current, picked];
      await context.read<SalonRepository>().saveHomeImages(next);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _replaceImage(List<String> current, int index) async {
    try {
      final picked = await pickImageAsDataUrl();
      if (picked == null || !mounted) return;
      final next = [...current];
      next[index] = picked;
      await context.read<SalonRepository>().saveHomeImages(next);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _move(List<String> current, int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= current.length) return;
    final next = [...current];
    final item = next.removeAt(index);
    next.insert(target, item);
    await context.read<SalonRepository>().saveHomeImages(next);
  }

  Future<void> _deleteImage(List<String> current, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá ảnh trang chủ?'),
        content: const Text('Ảnh này sẽ bị gỡ khỏi trang chủ.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final next = [...current]..removeAt(index);
    await context.read<SalonRepository>().saveHomeImages(next);
  }

  @override
  Widget build(BuildContext context) {
    return PublicLayout(
      currentRoute: '/admin/home-images',
      admin: true,
      showFooter: false,
      child: ListView(
        children: [
          SiteContent(
            child: FutureBuilder<List<String>>(
              future: _images,
              builder: (context, snapshot) {
                final list = snapshot.data ?? [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdminPageHeader(
                      eyebrow: 'QUẢN TRỊ ẢNH TRANG CHỦ',
                      title: 'Ảnh hiển thị trang chủ',
                      actionLabel: 'Thêm ảnh',
                      onAction: () => _addImage(list),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ảnh đầu tiên trong danh sách được dùng làm ảnh banner chính trên Trang chủ.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Chưa có ảnh trang chủ nào.',
                            style: TextStyle(color: AppColors.muted)),
                      )
                    else
                      Column(
                        children: List.generate(list.length, (i) {
                          final path = list[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: LocalAssetImage(
                                imagePath: path,
                                width: 80,
                                height: 56,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.storefront_outlined,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              title: Text(i == 0
                                  ? 'Ảnh #1 (Banner chính)'
                                  : 'Ảnh #${i + 1}'),
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    tooltip: 'Lên',
                                    icon:
                                        const Icon(Icons.arrow_upward_rounded),
                                    onPressed: i == 0
                                        ? null
                                        : () => _move(list, i, -1),
                                  ),
                                  IconButton(
                                    tooltip: 'Xuống',
                                    icon: const Icon(
                                        Icons.arrow_downward_rounded),
                                    onPressed: i == list.length - 1
                                        ? null
                                        : () => _move(list, i, 1),
                                  ),
                                  IconButton(
                                    tooltip: 'Đổi ảnh',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _replaceImage(list, i),
                                  ),
                                  IconButton(
                                    tooltip: 'Xoá',
                                    icon: const Icon(Icons.delete_outline,
                                        color: AppColors.error),
                                    onPressed: () => _deleteImage(list, i),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
