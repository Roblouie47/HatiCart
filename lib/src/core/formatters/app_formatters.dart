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

  static String percent(double value) => '${value.toStringAsFixed(0)}%';
}
