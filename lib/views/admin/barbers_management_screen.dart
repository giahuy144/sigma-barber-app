import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/barber_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../shared/local_asset_image.dart';
import '../shared/public_layout.dart';

/// Trang quản trị thợ cắt tóc: tìm kiếm, thêm, sửa, xoá, ẩn/hiện.
class BarbersManagementScreen extends StatefulWidget {
  const BarbersManagementScreen({super.key});

  @override
  State<BarbersManagementScreen> createState() =>
      _BarbersManagementScreenState();
}

class _BarbersManagementScreenState extends State<BarbersManagementScreen> {
  final _search = TextEditingController();
  SalonRepository? _salon;
  late Future<List<BarberModel>> _barbers;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final salon = context.read<SalonRepository>();
    if (!identical(salon, _salon)) {
      _salon?.removeListener(_reload);
      _salon = salon..addListener(_reload);
      _barbers = salon.getAllBarbers();
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() => _barbers = _salon!.getAllBarbers());
  }

  @override
  void dispose() {
    _salon?.removeListener(_reload);
    _search.dispose();
    super.dispose();
  }

  Future<void> _openEditor([BarberModel? current]) async {
    final result = await showDialog<BarberModel>(
      context: context,
      builder: (_) => _BarberDialog(barber: current),
    );
    if (result == null || !mounted) return;
    await context.read<SalonRepository>().saveBarber(result);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            current == null ? 'Đã thêm thợ cắt tóc.' : 'Đã cập nhật thợ cắt tóc.'),
      ),
    );
  }

  Future<void> _toggleActive(BarberModel barber) async {
    await context.read<SalonRepository>().saveBarber(BarberModel(
          id: barber.id,
          name: barber.name,
          avatarUrl: barber.avatarUrl,
          specialty: barber.specialty,
          shift: barber.shift,
          rating: barber.rating,
          isActive: !barber.isActive,
        ));
  }

  Future<void> _confirmDelete(BarberModel barber) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá thợ cắt tóc?'),
        content: Text('Bạn có chắc muốn xoá "${barber.name}"?'),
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
    await context.read<SalonRepository>().deleteBarber(barber.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã xoá "${barber.name}".')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PublicLayout(
      currentRoute: '/admin/barbers',
      admin: true,
      showFooter: false,
      child: ListView(
        children: [
          SiteContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('QUẢN TRỊ THỢ CẮT TÓC',
                            style: TextStyle(
                                color: AppColors.brand,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2)),
                        SizedBox(height: 6),
                        Text('Danh sách thợ cắt tóc',
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)),
                      ],
                    ),
                    PrimaryAction(
                      label: 'Thêm thợ',
                      icon: Icons.add_rounded,
                      onPressed: () => _openEditor(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Tìm theo tên hoặc chuyên môn...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                FutureBuilder<List<BarberModel>>(
                  future: _barbers,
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
                    final list = (snapshot.data ?? []).where((b) {
                      if (q.isEmpty) return true;
                      return b.name.toLowerCase().contains(q) ||
                          b.specialty.toLowerCase().contains(q);
                    }).toList();
                    if (list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Không tìm thấy thợ cắt tóc nào.',
                            style: TextStyle(color: AppColors.muted)),
                      );
                    }
                    return Column(
                      children: list
                          .map((b) => Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: ListTile(
                                  leading: LocalAssetImage(
                                    imagePath: b.avatarUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.person_outline_rounded,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  title: Text(b.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                    '${b.specialty.isEmpty ? "Chưa rõ chuyên môn" : b.specialty} • Ca: ${b.shift} • ${b.isActive ? "Đang làm" : "Tạm nghỉ"}',
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 13),
                                  ),
                                  trailing: Wrap(
                                    spacing: 4,
                                    children: [
                                      IconButton(
                                        tooltip: b.isActive
                                            ? 'Đánh dấu tạm nghỉ'
                                            : 'Đánh dấu đang làm',
                                        icon: Icon(b.isActive
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined),
                                        onPressed: () => _toggleActive(b),
                                      ),
                                      IconButton(
                                        tooltip: 'Sửa',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _openEditor(b),
                                      ),
                                      IconButton(
                                        tooltip: 'Xoá',
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppColors.error),
                                        onPressed: () => _confirmDelete(b),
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

class _BarberDialog extends StatefulWidget {
  const _BarberDialog({this.barber});
  final BarberModel? barber;

  @override
  State<_BarberDialog> createState() => _BarberDialogState();
}

class _BarberDialogState extends State<_BarberDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _specialty;
  late final TextEditingController _shift;
  late final TextEditingController _avatarUrl;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    final b = widget.barber;
    _name = TextEditingController(text: b?.name ?? '');
    _specialty = TextEditingController(text: b?.specialty ?? '');
    _shift = TextEditingController(text: b?.shift ?? '09:00 - 19:00');
    _avatarUrl = TextEditingController(text: b?.avatarUrl ?? '');
    _isActive = b?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _specialty.dispose();
    _shift.dispose();
    _avatarUrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final id = widget.barber?.id ??
        'barber-${DateTime.now().millisecondsSinceEpoch}';
    Navigator.of(context).pop(BarberModel(
      id: id,
      name: _name.text.trim(),
      specialty: _specialty.text.trim(),
      shift: _shift.text.trim().isEmpty ? '09:00 - 19:00' : _shift.text.trim(),
      avatarUrl: _avatarUrl.text.trim(),
      rating: widget.barber?.rating ?? 5.0,
      isActive: _isActive,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
            widget.barber == null ? 'Thêm thợ cắt tóc' : 'Sửa thợ cắt tóc'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Tên thợ *'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập tên thợ'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _specialty,
                    decoration: const InputDecoration(labelText: 'Chuyên môn'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _shift,
                    decoration: const InputDecoration(
                        labelText: 'Ca làm (vd: 09:00 - 19:00)'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _avatarUrl,
                    decoration:
                        const InputDecoration(labelText: 'Đường dẫn ảnh'),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang làm việc'),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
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
