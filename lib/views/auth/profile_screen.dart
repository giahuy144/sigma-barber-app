import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../view_models/auth_viewmodel.dart';
import '../shared/public_layout.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final user = context.read<AuthViewModel>().user;
      _name.text = user?.fullName ?? '';
      _phone.text = user?.phone ?? '';
      _email.text = user?.email ?? '';
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = context.watch<AuthViewModel>();
    final user = auth.user;
    return PublicLayout(
      currentRoute: '/profile',
      child: ListView(children: [
        SiteContent(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionHeading(title: strings.t('navAccount')),
            const SizedBox(height: 20),
            if (user == null)
              Center(
                  child: Column(children: [
                const Icon(Icons.account_circle_outlined,
                    size: 48, color: AppColors.brand),
                const SizedBox(height: 12),
                Text(strings.t('loginBody')),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: () => Navigator.of(context).pushNamed('/login'),
                    child: Text(strings.t('navLogin'))),
              ]))
            else ...[
              Form(
                  key: _formKey,
                  child: Column(children: [
                    TextFormField(
                      controller: _name,
                      decoration:
                          InputDecoration(labelText: strings.t('fullName')),
                      validator: (value) => value?.trim().isNotEmpty == true
                          ? null
                          : strings.t('required'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration:
                          InputDecoration(labelText: strings.t('phone')),
                      validator: (value) =>
                          RegExp(r'^0\d{9}$').hasMatch(value?.trim() ?? '')
                              ? null
                              : strings.t('invalidPhone'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _email,
                      readOnly: true,
                      enableInteractiveSelection: false,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        helperText: 'Email không thể thay đổi',
                        prefixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: auth.isLoading
                              ? null
                              : () async {
                                  if (!_formKey.currentState!.validate())
                                    return;
                                  final saved = await auth.updateProfile(
                                      _name.text.trim(), _phone.text.trim());
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(
                                    content: Text(saved
                                        ? strings.t('saveChanges')
                                        : strings.t('errorGeneric')),
                                  ));
                                },
                          child: auth.isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onBrand,
                                  ),
                                )
                              : Text(strings.t('saveChanges')),
                        )),
                  ])),
              const SizedBox(height: 24),
              ...[
                (
                  strings.t('appointmentsTitle'),
                  Icons.calendar_month_outlined,
                  '/appointments'
                ),
                (strings.t('priceTitle'), Icons.sell_outlined, '/pricing'),
              ].map((entry) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(entry.$2, color: AppColors.brand),
                    title: Text(entry.$1),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).pushNamed(entry.$3),
                  )),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: auth.isLoading
                    ? null
                    : () async {
                        await auth.signOut();
                        if (context.mounted)
                          Navigator.of(context)
                              .pushNamedAndRemoveUntil('/', (route) => false);
                      },
                icon: const Icon(Icons.logout_rounded),
                label: Text(strings.t('signOut')),
              ),
            ],
          ]),
        ))),
      ]),
    );
  }
}
