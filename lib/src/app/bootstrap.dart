import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/database_provider.dart';
import '../core/services/ad_service.dart';
import '../core/services/firebase_bootstrap_service.dart';
import '../core/services/notification_service.dart';
import '../features/groups/application/group_providers.dart';

final bootstrapProvider = FutureProvider<void>((ref) async {
  final database = ref.watch(databaseProvider);
  await database.initializeAppState();
  await ref.read(firebaseBootstrapProvider.future);
  final notificationService = ref.read(notificationServiceProvider);
  await notificationService.initialize();
  final reminders = await ref.read(expenseRepositoryProvider).getAllReminders();
  await notificationService.syncScheduledReminders(
    reminders
        .map(
          (reminder) => ScheduledReminderRequest(
            id: reminder.id,
            title: reminder.title,
            body: reminder.body?.trim().isNotEmpty == true
                ? reminder.body!.trim()
                : reminder.title,
            dueAt: reminder.dueAt,
            enabled:
                reminder.notificationsEnabled &&
                !reminder.isCompleted &&
                reminder.dueAt.isAfter(DateTime.now()),
          ),
        )
        .toList(),
  );
  await ref.read(adServiceProvider).initialize();
});
