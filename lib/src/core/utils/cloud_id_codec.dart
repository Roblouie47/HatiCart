class CloudIdCodec {
  const CloudIdCodec._();

  static String group(String householdId) => 'cloud:group:$householdId';

  static String member(String householdId, String memberId) =>
      'cloud:member:$householdId:$memberId';

  static String expense(String householdId, String expenseId) =>
      'cloud:expense:$householdId:$expenseId';

  static String reminder(String householdId, String reminderId) =>
      'cloud:reminder:$householdId:$reminderId';

  static String payment(String householdId, String paymentId) =>
      'cloud:payment:$householdId:$paymentId';

  static String list(String householdId, String listId) =>
      'cloud:list:$householdId:$listId';

  static String listItem(String householdId, String listId, String listItemId) =>
      'cloud:list_item:$householdId:$listId:$listItemId';

  static String priceEntry(String householdId, String entryId) =>
      'cloud:price_entry:$householdId:$entryId';

  static bool isCloudGroup(String value) => value.startsWith('cloud:group:');

  static bool isCloudMember(String value) => value.startsWith('cloud:member:');

  static bool isCloudExpense(String value) => value.startsWith('cloud:expense:');

  static bool isCloudReminder(String value) =>
      value.startsWith('cloud:reminder:');

  static bool isCloudPayment(String value) =>
      value.startsWith('cloud:payment:');

  static bool isCloudList(String value) => value.startsWith('cloud:list:');

  static bool isCloudListItem(String value) =>
      value.startsWith('cloud:list_item:');

  static bool isCloudPriceEntry(String value) =>
      value.startsWith('cloud:price_entry:');

  static String groupDocId(String encoded) => _parts(encoded, expected: 3)[2];

  static ({String householdId, String memberId}) memberParts(String encoded) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], memberId: parts[3]);
  }

  static ({String householdId, String expenseId}) expenseParts(String encoded) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], expenseId: parts[3]);
  }

  static ({String householdId, String reminderId}) reminderParts(
    String encoded,
  ) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], reminderId: parts[3]);
  }

  static ({String householdId, String paymentId}) paymentParts(String encoded) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], paymentId: parts[3]);
  }

  static ({String householdId, String listId}) listParts(String encoded) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], listId: parts[3]);
  }

  static ({String householdId, String listId, String listItemId})
  listItemParts(String encoded) {
    final parts = _parts(encoded, expected: 5);
    return (householdId: parts[2], listId: parts[3], listItemId: parts[4]);
  }

  static ({String householdId, String entryId}) priceEntryParts(String encoded) {
    final parts = _parts(encoded, expected: 4);
    return (householdId: parts[2], entryId: parts[3]);
  }

  static List<String> _parts(String encoded, {required int expected}) {
    final parts = encoded.split(':');
    if (parts.length != expected) {
      throw FormatException('Invalid cloud ID format: $encoded');
    }
    return parts;
  }
}
