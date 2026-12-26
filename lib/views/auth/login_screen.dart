import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../shared/public_layout.dart';
import 'register_screen.dart';

final RegExp _emailPattern = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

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

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.signIn(_email.text.trim(), _password.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        auth.isAdmin ? '/admin' : '/main',
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(auth.error ?? AppStrings.of(context).t('errorGeneric'))));
    }
  }

  Future<void> _forgotPassword() async {
    final sentTo = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(initialEmail: _email.text.trim()),
    );
    if (!mounted || sentTo == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã gửi email đặt lại mật khẩu tới $sentTo.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = context.watch<AuthViewModel>();
    return PublicLayout(
      currentRoute: '/login',
      child: ListView(children: [
        SiteContent(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: Form(
            key: _form,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(strings.t('accountEyebrow'),
                  style: const TextStyle(
                      color: AppColors.brand,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2)),
              const SizedBox(height: 14),
              SectionHeading(
                  title: strings.t('navLogin'), body: strings.t('loginBody')),
              const SizedBox(height: 22),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) => _emailPattern
                        .hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Email không hợp lệ.',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(labelText: strings.t('password')),
                validator: (value) => (value?.length ?? 0) >= 6
                    ? null
                    : strings.t('passwordLength'),
                onFieldSubmitted: (_) {
                  if (!auth.isLoading) _login();
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: auth.isLoading ? null : _forgotPassword,
                  child: Text(strings.t('forgotPassword')),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: auth.isLoading ? null : _login,
                  child: auth.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.onBrand))
                      : Text(strings.t('navLogin')),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                  child: Wrap(alignment: WrapAlignment.center, children: [
                Text(strings.t('noAccount')),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const RegisterScreen())),
                  child: Text(strings.t('registerLink')),
                ),
              ])),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushReplacementNamed('/main'),
                  child: const Text('Tiếp tục xem với tư cách khách'),
                ),
              ),
            ]),
          ),
        ))),
      ]),
    );
  }
}

/// Dialog nhập email để gửi yêu cầu đặt lại mật khẩu.
class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  bool _submitting = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final strings = AppStrings.of(context);
    final auth = context.read<AuthViewModel>();
    setState(() => _submitting = true);
    final ok = await auth.resetPassword(_email.text.trim());
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(_email.text.trim());
      return;
    }
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(auth.error ?? strings.t('errorGeneric'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(strings.t('forgotPassword')),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _email,
          autofocus: true,
          enabled: !_submitting,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email',
            hintText: 'ban@example.com',
          ),
          validator: (value) => _emailPattern.hasMatch(value?.trim() ?? '')
              ? null
              : 'Email không hợp lệ.',
          onFieldSubmitted: (_) {
            if (!_submitting) _submit();
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(strings.t('cancel')),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onBrand,
                  ),
                )
              : Text(strings.t('apply')),
        ),
      ],
    );
  }
}
