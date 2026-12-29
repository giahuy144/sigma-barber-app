import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Loads the app's ARB catalog at runtime so display copy stays out of widgets.
class AppStrings {
  const AppStrings(this._values);

  final Map<String, dynamic> _values;

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings)!;

  String t(String key, [Map<String, Object> values = const {}]) {
    var value = _values[key]?.toString() ?? key;
    for (final entry in values.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value.toString());
    }
    return value;
  }

  static const delegate = _AppStringsDelegate();
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'vi';

  @override
  Future<AppStrings> load(Locale locale) async {
    final source = await rootBundle.loadString('assets/l10n/app_vi.arb');
    return AppStrings(Map<String, dynamic>.from(jsonDecode(source) as Map));
  }

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
