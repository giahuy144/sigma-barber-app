// TODO (TV1): Thông tin cá nhân & Đăng xuất.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../view_models/auth_viewmodel.dart';
import 'login_screen.dart';
import 'register_screen.dart' show phoneRegex;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthViewModel>().user;
    _name = TextEditingController(text: user?.fullName);
    _phone = TextEditingController(text: user?.phone);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.updateProfile(_name.text.trim(), _phone.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(ok ? 'Đã lưu' : auth.error!)));
  }

  Future<void> _logout() async {
    await context.read<AuthViewModel>().signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ cá nhân')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 48)),
            const SizedBox(height: 8),
            Center(child: Text(auth.user?.email ?? '')),
            const SizedBox(height: 24),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Họ tên'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Nhập họ tên' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại'),
              validator: (v) => phoneRegex.hasMatch((v ?? '').trim())
                  ? null
                  : 'SĐT không hợp lệ',
            ),
            const SizedBox(height: 24),
            ElevatedButton(
                onPressed: auth.isLoading ? null : _save,
                child: const Text('Lưu thay đổi')),
            TextButton(onPressed: _logout, child: const Text('Đăng xuất')),
          ],
        ),
      ),
    );
  }
}
