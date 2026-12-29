import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../shared/public_layout.dart';

String _normalizePhone(String raw) =>
    raw.replaceAll(RegExp(r'[\s.\-()]'), '').trim();

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.redirectRoute,
    this.redirectArguments,
  });

  final String? redirectRoute;
  final Object? redirectArguments;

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
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _submitError;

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
    FocusScope.of(context).unfocus();
    setState(() => _submitError = null);
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthViewModel>();
    final ok = await auth.register(
      _name.text.trim(),
      _normalizePhone(_phone.text),
      _email.text.trim(),
      _password.text,
    );
    if (!mounted) return;
    if (ok) {
      final target = widget.redirectRoute;
      if (target != null && target.isNotEmpty && !target.startsWith('/admin')) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          target,
          (route) => false,
          arguments: widget.redirectArguments,
        );
      } else {
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/main', (route) => false);
      }
    } else {
      final message = auth.error ?? AppStrings.of(context).t('errorGeneric');
      setState(() => _submitError = message);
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
                onChanged: (_) {
                  if (_submitError != null) setState(() => _submitError = null);
                },
                validator: (value) =>
                    RegExp(r'^0\d{9}$').hasMatch(_normalizePhone(value ?? ''))
                        ? null
                        : strings.t('invalidPhone'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
                onChanged: (_) {
                  if (_submitError != null) setState(() => _submitError = null);
                },
                validator: (value) => RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$')
                        .hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Email không hợp lệ.',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: strings.t('password'),
                  suffixIcon: IconButton(
                    tooltip:
                        _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                onChanged: (_) {
                  if (_submitError != null) setState(() => _submitError = null);
                },
                validator: (value) => (value?.length ?? 0) >= 6
                    ? null
                    : strings.t('passwordLength'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirm,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  labelText: strings.t('confirmPassword'),
                  suffixIcon: IconButton(
                    tooltip:
                        _obscureConfirm ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    icon: Icon(_obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
                onChanged: (_) {
                  if (_submitError != null) setState(() => _submitError = null);
                },
                validator: (value) => value == _password.text
                    ? null
                    : strings.t('passwordMismatch'),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _submitError!,
                          style: const TextStyle(
                              color: AppColors.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ] else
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
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pushReplacementNamed('/login');
                      }
                    },
                    child: Text(strings.t('navLogin'))),
              ])),
            ]),
          ),
        ))),
      ]),
    );
  }
}
