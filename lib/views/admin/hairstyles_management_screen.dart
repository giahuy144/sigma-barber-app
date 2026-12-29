import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/web_image_picker.dart';
import '../../data/models/hairstyle_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Trang quản trị kiểu tóc: tìm kiếm, thêm, sửa, xoá (tải ảnh từ máy).
class HairstylesManagementScreen extends StatefulWidget {
  const HairstylesManagementScreen({super.key});

  @override
  State<HairstylesManagementScreen> createState() =>
      _HairstylesManagementScreenState();
}

class _HairstylesManagementScreenState
    extends State<HairstylesManagementScreen> {
  final _search = TextEditingController();
  SalonRepository? _salon;
  late Future<List<HairstyleModel>> _hairstyles;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _hairstyles = salon.getHairstyles();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _hairstyles = _salon!.getHairstyles());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    _search.dispose();
    super.dispose();
  }

  Future<void> _openEditor([HairstyleModel? current]) async {
    final result = await showDialog<HairstyleModel>(
      context: context,
      builder: (_) => _HairstyleDialog(hairstyle: current),
    );
    if (result == null || !mounted) return;
    await context.read<SalonRepository>().saveHairstyle(result);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            current == null ? 'Đã thêm kiểu tóc.' : 'Đã cập nhật kiểu tóc.'),
      ),
    );
  }

  Future<void> _confirmDelete(HairstyleModel style) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá kiểu tóc?'),
        content: Text('Bạn có chắc muốn xoá "${style.name}"?'),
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
    await context.read<SalonRepository>().deleteHairstyle(style.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã xoá "${style.name}".')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PublicLayout(
      currentRoute: '/admin/hairstyles',
      admin: true,
      showFooter: false,
      child: ListView(
        children: [
          SiteContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminPageHeader(
                  eyebrow: 'QUẢN TRỊ KIỂU TÓC',
                  title: 'Danh sách kiểu tóc',
                  actionLabel: 'Thêm kiểu tóc',
                  onAction: () => _openEditor(),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Tìm theo tên hoặc mô tả...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                FutureBuilder<List<HairstyleModel>>(
                  future: _hairstyles,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    final q = _search.text.trim().toLowerCase();
                    final list = (snapshot.data ?? []).where((h) {
                      if (q.isEmpty) return true;
                      return h.name.toLowerCase().contains(q) ||
                          h.description.toLowerCase().contains(q);
                    }).toList();
                    if (list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Không tìm thấy kiểu tóc nào.',
                            style: TextStyle(color: AppColors.muted)),
                      );
                    }
                    return Column(
                      children: list
                          .map((h) => Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: ListTile(
                                  leading: LocalAssetImage(
                                    imagePath: h.imageUrl,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.face_retouching_natural,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  title: Text(h.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                    h.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 13),
                                  ),
                                  trailing: Wrap(
                                    spacing: 4,
                                    children: [
                                      IconButton(
                                        tooltip: 'Sửa',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _openEditor(h),
                                      ),
                                      IconButton(
                                        tooltip: 'Xoá',
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppColors.error),
                                        onPressed: () => _confirmDelete(h),
                                      ),
                                    ],
                                  ),
                                ),
                              ))
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HairstyleDialog extends StatefulWidget {
  const _HairstyleDialog({this.hairstyle});
  final HairstyleModel? hairstyle;

  @override
  State<_HairstyleDialog> createState() => _HairstyleDialogState();
}

class _HairstyleDialogState extends State<_HairstyleDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  String _imageUrl = '';
  String? _imageError;

  @override
  void initState() {
    super.initState();
    final h = widget.hairstyle;
    _name = TextEditingController(text: h?.name ?? '');
    _description = TextEditingController(text: h?.description ?? '');
    _imageUrl = h?.imageUrl ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      setState(() => _imageError = null);
      final dataUrl = await pickImageAsDataUrl();
      if (dataUrl != null && mounted) {
        setState(() => _imageUrl = dataUrl);
      }
    } catch (e) {
      if (mounted) {
        setState(
            () => _imageError = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final id = widget.hairstyle?.id ??
        'style-${DateTime.now().millisecondsSinceEpoch}';
    Navigator.of(context).pop(HairstyleModel(
      id: id,
      name: _name.text.trim(),
      description: _description.text.trim(),
      imageUrl: _imageUrl,
      tag: widget.hairstyle?.tag ?? 'Phổ biến',
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title:
            Text(widget.hairstyle == null ? 'Thêm kiểu tóc' : 'Sửa kiểu tóc'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _name,
                    decoration:
                        const InputDecoration(labelText: 'Tên kiểu tóc *'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập tên kiểu tóc'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Mô tả'),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(_imageUrl.isEmpty ? 'Chọn ảnh' : 'Đổi ảnh'),
                      ),
                      if (_imageUrl.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => setState(() => _imageUrl = ''),
                          child: const Text('Xoá ảnh',
                              style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ],
                  ),
                  if (_imageError != null) ...[
                    const SizedBox(height: 6),
                    Text(_imageError!,
                        style: const TextStyle(
                            color: AppColors.error, fontSize: 12)),
                  ],
                  if (_imageUrl.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    LocalAssetImage(
                      imagePath: _imageUrl,
                      height: 140,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(onPressed: _save, child: const Text('Lưu')),
        ],
      );
}
