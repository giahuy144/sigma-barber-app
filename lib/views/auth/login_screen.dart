import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../shared/public_layout.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.signIn(_identifier.text.trim(), _password.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        auth.isAdmin ? '/admin/pricing' : '/appointments',
        (route) => route.isFirst,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(auth.error ?? AppStrings.of(context).t('errorGeneric'))));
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
                  title: strings.t('navLogin'), body: strings.t('loginBody')),
              const SizedBox(height: 22),
              TextFormField(
                controller: _identifier,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: strings.t('phone')),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  return RegExp(r'^0\d{9}$').hasMatch(text) ||
                          text.contains('@')
                      ? null
                      : strings.t('invalidPhone');
                },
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
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: auth.isLoading ? null : _login,
                  child: auth.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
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
            ]),
          ),
        ))),
      ]),
    );
  }
}
