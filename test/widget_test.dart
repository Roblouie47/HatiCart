import 'package:flutter_test/flutter_test.dart';
import 'package:hati_cart/src/core/formatters/app_formatters.dart';

void main() {
  test('currency formatter returns PHP label', () {
    expect(AppFormatters.currency(123.45), contains('PHP'));
  });
}
