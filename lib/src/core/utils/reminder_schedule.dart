DateTime nextReminderDueAt(
  DateTime dueAt,
  String recurrenceRule, {
  DateTime? after,
}) {
  final anchor = after ?? DateTime.now();
  var next = dueAt;
  var guard = 0;

  while (!next.isAfter(anchor) && guard < 400) {
    next = advanceReminderCycle(next, recurrenceRule);
    guard += 1;
  }

  return next;
}

DateTime advanceReminderCycle(DateTime dueAt, String recurrenceRule) {
  switch (recurrenceRule.trim().toLowerCase()) {
    case 'weekly':
      return dueAt.add(const Duration(days: 7));
    case 'monthly':
      return _addMonthsPreservingDay(dueAt, 1);
    case 'yearly':
      return _addYearsPreservingDay(dueAt, 1);
    default:
      return dueAt;
  }
}

DateTime _addMonthsPreservingDay(DateTime value, int months) {
  final totalMonths = (value.year * 12) + value.month - 1 + months;
  final year = totalMonths ~/ 12;
  final month = (totalMonths % 12) + 1;
  final day = value.day <= _daysInMonth(year, month)
      ? value.day
      : _daysInMonth(year, month);

  return DateTime(
    year,
    month,
    day,
    value.hour,
    value.minute,
    value.second,
    value.millisecond,
    value.microsecond,
  );
}

DateTime _addYearsPreservingDay(DateTime value, int years) {
  final targetYear = value.year + years;
  final day = value.day <= _daysInMonth(targetYear, value.month)
      ? value.day
      : _daysInMonth(targetYear, value.month);

  return DateTime(
    targetYear,
    value.month,
    day,
    value.hour,
    value.minute,
    value.second,
    value.millisecond,
    value.microsecond,
  );
}

int _daysInMonth(int year, int month) {
  if (month == DateTime.february) {
    final isLeapYear = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
    return isLeapYear ? 29 : 28;
  }

  const thirtyDayMonths = <int>{4, 6, 9, 11};
  return thirtyDayMonths.contains(month) ? 30 : 31;
}
