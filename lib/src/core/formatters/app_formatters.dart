import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

class AppFormatters {
  const AppFormatters._();

  static String currency(
    double amount, {
    String currencyCode = AppConstants.defaultCurrencyCode,
  }) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: currencyCode == 'PHP' ? 'PHP ' : '$currencyCode ',
      decimalDigits: 2,
    ).format(amount);
  }

  static String date(DateTime value) => DateFormat('MMM d, y').format(value);

  static String shortDate(DateTime value) => DateFormat('MMM d').format(value);

  static String dateTime(DateTime value) =>
      DateFormat('MMM d, y - h:mm a').format(value);

  static String shortDay(DateTime value) => DateFormat('EEE').format(value);

  static String percent(double value) => '${value.toStringAsFixed(0)}%';

  static String currencyRange(
    double minimum,
    double maximum, {
    String currencyCode = AppConstants.defaultCurrencyCode,
  }) {
    if ((maximum - minimum).abs() < 0.009) {
      return currency(maximum, currencyCode: currencyCode);
    }
    return '${currency(minimum, currencyCode: currencyCode)} - ${currency(maximum, currencyCode: currencyCode)}';
  }
}
