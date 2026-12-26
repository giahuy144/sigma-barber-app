import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../shared/public_layout.dart';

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
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.register(_name.text.trim(), _phone.text.trim(),
        _email.text.trim(), _password.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/main', (route) => false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(auth.error ?? AppStrings.of(context).t('errorGeneric'))),
      );
    }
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
                title: strings.t('registerLink'),
                body: strings.t('registerBody'),
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: strings.t('fullName')),
                validator: (value) => value?.trim().isNotEmpty == true
                    ? null
                    : strings.t('required'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: strings.t('phone')),
                validator: (value) =>
                    RegExp(r'^0\d{9}$').hasMatch(value?.trim() ?? '')
                        ? null
                        : strings.t('invalidPhone'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) => RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$')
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
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirm,
                obscureText: true,
                decoration:
                    InputDecoration(labelText: strings.t('confirmPassword')),
                validator: (value) => value == _password.text
                    ? null
                    : strings.t('passwordMismatch'),
              ),
              const SizedBox(height: 20),
              SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: auth.isLoading ? null : _register,
                    child: auth.isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.onBrand))
                        : Text(strings.t('createAccount')),
                  )),
              const SizedBox(height: 10),
              Center(
                  child: Wrap(alignment: WrapAlignment.center, children: [
                Text(strings.t('hasAccount')),
                TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(strings.t('navLogin'))),
              ])),
            ]),
          ),
        ))),
      ]),
    );
  }
}
