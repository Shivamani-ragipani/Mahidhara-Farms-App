import 'package:flutter_test/flutter_test.dart';
import 'package:mahidhara_farms/i18n/app_strings.dart';

void main() {
  test('English default, Telugu and Hindi translate, fallback works', () {
    expect(AppStrings.t('en', 'place_order'), 'Place order');
    expect(AppStrings.t('te', 'place_order'), 'ఆర్డర్ చేయండి');
    expect(AppStrings.t('hi', 'place_order'), 'ऑर्डर करें');
    expect(AppStrings.t('xx', 'place_order'), 'Place order');
    expect(AppStrings.productName('te', 'sambar_powder', 'Sambar Powder'),
        'సాంబార్ పొడి');
    expect(AppStrings.productName('hi', 'wheat_flour', 'Wheat Flour'),
        'गेहूं का आटा');
    expect(AppStrings.productDesc('te', 'unknown', 'fallback'), 'fallback');
  });
}
