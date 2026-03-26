import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

final appSettingsProvider = StreamProvider<AppSetting?>((ref) {
  return ref.watch(databaseProvider).watchDefaultSettings();
});

final settingsControllerProvider = Provider<SettingsController>((ref) {
  return SettingsController(ref.watch(databaseProvider));
});

class SettingsController {
  SettingsController(this._db);

  final AppDatabase _db;

  Future<void> update({
    String? currencyCode,
    bool? onboardingCompleted,
    bool? notificationsEnabled,
    bool? adsEnabled,
    bool? useDarkMode,
  }) async {
    final current =
        await (_db.select(_db.appSettings)
              ..where((tbl) => tbl.id.equals(AppConstants.defaultSettingsId)))
            .getSingleOrNull();
    final now = DateTime.now();

    await _db.upsertSettings(
      AppSettingsCompanion(
        id: const Value(AppConstants.defaultSettingsId),
        currencyCode: Value(
          currencyCode ??
              current?.currencyCode ??
              AppConstants.defaultCurrencyCode,
        ),
        onboardingCompleted: Value(
          onboardingCompleted ?? current?.onboardingCompleted ?? false,
        ),
        notificationsEnabled: Value(
          notificationsEnabled ?? current?.notificationsEnabled ?? true,
        ),
        adsEnabled: Value(adsEnabled ?? current?.adsEnabled ?? true),
        useDarkMode: Value(useDarkMode ?? current?.useDarkMode ?? false),
        createdAt: Value(current?.createdAt ?? now),
        updatedAt: Value(now),
      ),
    );
  }
}
