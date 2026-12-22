// TODO (TV1): Đăng nhập (Khách & Admin dùng chung).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../view_models/auth_viewmodel.dart';
import 'register_screen.dart';
import 'splash_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _show(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.signIn(_email.text.trim(), _password.text);
    if (!mounted) return;
    if (ok) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => homeFor(auth)));
    } else {
      _show(auth.error ?? 'Đăng nhập thất bại');
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@'))
      return _show('Nhập email trước rồi bấm Quên mật khẩu');
    final auth = context.read<AuthViewModel>();
    final ok = await auth.resetPassword(email);
    if (!mounted) return;
    _show(ok ? 'Đã gửi email đặt lại mật khẩu' : auth.error!);
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AuthViewModel>().isLoading;
    return Scaffold(
      appBar: AppBar(title: const Text('Đăng nhập')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) =>
                  v != null && v.contains('@') ? null : 'Email không hợp lệ',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu'),
              validator: (v) =>
                  (v?.length ?? 0) >= 6 ? null : 'Ít nhất 6 ký tự',
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: loading ? null : _forgot,
                  child: const Text('Quên mật khẩu?')),
            ),
            ElevatedButton(
              onPressed: loading ? null : _login,
              child: Text(loading ? 'Đang xử lý...' : 'Đăng nhập'),
            ),
            TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen())),
              child: const Text('Chưa có tài khoản? Đăng ký'),
            ),
          ],
        ),
      ),
    );
  }
}
