import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/database_provider.dart';
import '../core/services/ad_service.dart';
import '../core/services/notification_service.dart';

final bootstrapProvider = FutureProvider<void>((ref) async {
  final database = ref.watch(databaseProvider);
  await database.seedDemoData();
  await ref.read(notificationServiceProvider).initialize();
  await ref.read(adServiceProvider).initialize();
});
