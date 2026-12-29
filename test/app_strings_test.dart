import 'package:flutter_test/flutter_test.dart';
import 'package:tlio/l10n/app_strings.dart';

void main() {
  test('everything is written in both languages', () {
    expect(AppStrings.keysIn('en'), AppStrings.keysIn('fr'));
  });
}
