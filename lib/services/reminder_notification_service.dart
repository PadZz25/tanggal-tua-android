import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminder.dart';
import 'android_platform_service.dart';

const String dailyReminderChannelId = 'daily_reminder';
const String dailyReminderChannelName = 'Pengingat Harian';
const String dailyReminderChannelDescription =
    'Pengingat lokal harian untuk mencatat keuangan';
const String dailyReminderTitle = 'Tanggal Tua';
const String dailyReminderBody =
    'Belum catat hari ini? Sisihkan 10 detik biar jatahmu tetap akurat.';

/// Structured payload so future direct-reply actions plug in cleanly.
const String dailyReminderPayload =
    '{"action":"quick_add","source":"daily_reminder"}';

abstract class ReminderNotificationClient {
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  });
  Future<String?> getLaunchPayload();
  Future<bool> requestPermission();
  Future<bool> areNotificationsEnabled();
  Future<void> cancelAllDailyReminders();
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  });
}

class FlutterLocalReminderClient implements ReminderNotificationClient {
  FlutterLocalReminderClient(this._platformService);

  final AndroidPlatformService _platformService;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> _configureTimeZone() async {
    tz_data.initializeTimeZones();
    final tzName = await _platformService.getLocalTimeZone();
    if (tzName != null && tzName.isNotEmpty) {
      try {
        tz.setLocalLocation(tz.getLocation(tzName));
        return;
      } catch (_) {
        // Fall through to fixed offset fallback.
      }
    }
    final offsetHours = DateTime.now().timeZoneOffset.inHours;
    // POSIX Etc/GMT signs are inverted compared to ISO offsets.
    final invertedSign = offsetHours >= 0 ? '-' : '+';
    final etcName = 'Etc/GMT$invertedSign${offsetHours.abs()}';
    try {
      tz.setLocalLocation(tz.getLocation(etcName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {
    if (_initialized) return;
    await _configureTimeZone();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap(response.payload);
      },
    );
    _initialized = true;
  }

  @override
  Future<String?> getLaunchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp == true) {
      return details?.notificationResponse?.payload;
    }
    return null;
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;
    return (await android.requestNotificationsPermission()) ?? false;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;
    return (await android.areNotificationsEnabled()) ?? false;
  }

  @override
  Future<void> cancelAllDailyReminders() async {
    for (final id in allDailyReminderNotificationIds) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        dailyReminderChannelId,
        dailyReminderChannelName,
        channelDescription: dailyReminderChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.reminder,
        icon: '@mipmap/ic_launcher',
      ),
    );
    for (final slot in slots) {
      final scheduled = tz.TZDateTime(
        tz.local,
        slot.scheduledAt.year,
        slot.scheduledAt.month,
        slot.scheduledAt.day,
        slot.scheduledAt.hour,
        slot.scheduledAt.minute,
      );
      await _plugin.zonedSchedule(
        id: slot.id,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: payload,
        matchDateTimeComponents: slot.repeatWeekly
            ? DateTimeComponents.dayOfWeekAndTime
            : null,
      );
    }
  }
}

class NoopReminderNotificationClient implements ReminderNotificationClient {
  @override
  Future<bool> areNotificationsEnabled() async => false;

  @override
  Future<void> cancelAllDailyReminders() async {}

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> scheduleSlots({
    required List<ReminderScheduleSlot> slots,
    required String title,
    required String body,
    required String payload,
  }) async {}
}

Future<void> syncDailyReminderNotification({
  required ReminderNotificationClient client,
  required bool enabled,
  required String reminderTime,
  required bool isLoggedToday,
  required DateTime now,
}) async {
  await client.cancelAllDailyReminders();
  if (!enabled) return;

  final slots = computeDailyReminderSlots(
    now: now,
    reminderTime: reminderTime,
    isLoggedToday: isLoggedToday,
  );
  if (slots.isEmpty) return;

  await client.scheduleSlots(
    slots: slots,
    title: dailyReminderTitle,
    body: dailyReminderBody,
    payload: dailyReminderPayload,
  );
}
