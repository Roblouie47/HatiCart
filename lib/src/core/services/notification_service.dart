import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz.initializeTimeZones();
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Manila'));
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<bool> scheduleReminder({
    required String id,
    required String title,
    required String body,
    required DateTime dueAt,
  }) async {
    await initialize();
    final granted = await requestPermission();
    if (!granted || dueAt.isBefore(DateTime.now())) {
      return false;
    }

    final schedule = tz.TZDateTime.from(dueAt, tz.local);

    await _plugin.zonedSchedule(
      id: id.hashCode & 0x7fffffff,
      title: title,
      body: body,
      scheduledDate: schedule,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'haticart-reminders',
          'HatiCart reminders',
          channelDescription:
              'Household balance and grocery planning reminders.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  Future<void> cancelReminder(String id) async {
    await initialize();
    await _plugin.cancel(id: id.hashCode & 0x7fffffff);
  }
}
