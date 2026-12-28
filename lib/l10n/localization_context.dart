import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import 'app_strings.dart';

extension LocalizationContext on BuildContext {
  String get currentLanguage => read<SettingsProvider>().language;

  String tr(String key) => AppStrings.get(key, language: currentLanguage);

  String watchTr(String key) {
    final settings = watch<SettingsProvider>();
    return AppStrings.get(key, language: settings.language);
  }
}

extension CountedText on BuildContext {
  /// [key] in its singular or plural form, with `{n}` replaced.
  String trCount(String key, int n) {
    final one = currentLanguage == 'fr' ? n.abs() < 2 : n == 1;
    return tr('$key.${one ? 'one' : 'many'}').replaceAll('{n}', number(n));
  }

  /// 1400 as `1 400` or `1,400`.
  String number(int n) =>
      NumberFormat.decimalPattern(currentLanguage).format(n).replaceAll('\u202f', '\u00a0');
}
