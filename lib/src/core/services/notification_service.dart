import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

class ScheduledReminderRequest {
  const ScheduledReminderRequest({
    required this.id,
    required this.title,
    required this.body,
    required this.dueAt,
    required this.enabled,
  });

  final String id;
  final String title;
  final String body;
  final DateTime dueAt;
  final bool enabled;
}

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  static const AndroidNotificationChannel _reminderChannel =
      AndroidNotificationChannel(
        'haticart-reminders',
        'HatiCart reminders',
        description: 'Household balance and grocery planning reminders.',
        importance: Importance.defaultImportance,
      );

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
      android: AndroidInitializationSettings('@drawable/ic_stat_haticart'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _plugin.initialize(settings: settings);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_reminderChannel);
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();

    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<bool> scheduleReminder({
    required String id,
    required String title,
    required String body,
    required DateTime dueAt,
    bool requestPermission = true,
  }) async {
    await initialize();
    final granted = !requestPermission || await this.requestPermission();
    if (!granted || !dueAt.isAfter(DateTime.now())) {
      return false;
    }

    final notificationId = _notificationId(id);
    final schedule = tz.TZDateTime.from(dueAt, tz.local);

    await _plugin.cancel(id: notificationId);
    await _plugin.zonedSchedule(
      id: notificationId,
      title: title,
      body: body,
      scheduledDate: schedule,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _reminderChannel.id,
          _reminderChannel.name,
          channelDescription: _reminderChannel.description,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: AppConstants.notificationIconName,
          channelShowBadge: false,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  Future<void> cancelReminder(String id) async {
    await initialize();
    await _plugin.cancel(id: _notificationId(id));
  }

  Future<void> syncScheduledReminders(
    Iterable<ScheduledReminderRequest> reminders,
  ) async {
    await initialize();

    final pending = await _plugin.pendingNotificationRequests();
    final desiredIds = reminders
        .map((reminder) => _notificationId(reminder.id))
        .toSet();

    for (final request in pending) {
      if (!desiredIds.contains(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }

    for (final reminder in reminders) {
      if (!reminder.enabled || !reminder.dueAt.isAfter(DateTime.now())) {
        await cancelReminder(reminder.id);
        continue;
      }
      await scheduleReminder(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        dueAt: reminder.dueAt,
        requestPermission: false,
      );
    }
  }

  int _notificationId(String id) => id.hashCode & 0x7fffffff;
}
