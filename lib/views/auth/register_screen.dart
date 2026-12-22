// TODO (TV1): Đăng ký khách hàng.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../view_models/auth_viewmodel.dart';
import 'splash_screen.dart';

final phoneRegex = RegExp(r'^0\d{9}$');

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.register(_name.text.trim(), _phone.text.trim(),
        _email.text.trim(), _password.text);
    if (!mounted) return;
    if (ok) {
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => homeFor(auth)), (_) => false);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.error!)));
    }
  }

  Widget _field(
          TextEditingController c, String label, String? Function(String) check,
          {bool hidden = false, TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: c,
          obscureText: hidden,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
          validator: (v) => check(v ?? ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AuthViewModel>().isLoading;
    return Scaffold(
      appBar: AppBar(title: const Text('Đăng ký')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              _field(_name, 'Họ tên',
                  (v) => v.trim().isEmpty ? 'Nhập họ tên' : null),
              _field(
                  _phone,
                  'Số điện thoại',
                  (v) => phoneRegex.hasMatch(v.trim())
                      ? null
                      : 'SĐT gồm 10 số, bắt đầu bằng 0',
                  type: TextInputType.phone),
              _field(_email, 'Email',
                  (v) => v.contains('@') ? null : 'Email không hợp lệ',
                  type: TextInputType.emailAddress),
              _field(_password, 'Mật khẩu',
                  (v) => v.length >= 6 ? null : 'Ít nhất 6 ký tự',
                  hidden: true),
              ElevatedButton(
                onPressed: loading ? null : _register,
                child: Text(loading ? 'Đang xử lý...' : 'Tạo tài khoản'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
