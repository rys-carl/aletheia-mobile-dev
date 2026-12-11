import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Manages local on-device scheduled notifications for birthday and follow-up
/// reminders.
abstract final class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static final StreamController<String> _tapController =
      StreamController<String>.broadcast();

  static bool _initialized = false;
  static String? _pendingPayload;

  /// Broadcasts a notification payload (`memory:<id>` or `person:<id>`) when
  /// the user taps a reminder notification while the app is running.
  static Stream<String> get onReminderTap => _tapController.stream;

  /// Returns and clears any payload that launched the app from a terminated
  /// state via notification tap.
  static String? consumePendingPayload() {
    final payload = _pendingPayload;
    _pendingPayload = null;
    return payload;
  }

  static Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _pendingPayload = payload;
          _tapController.add(payload);
        }
      },
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final payload = launchDetails?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        _pendingPayload = payload;
      }
    }

    _initialized = true;
  }

  static Future<void> requestPermissions() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();

    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static int notificationIdFor(String reminderId) =>
      'rem:$reminderId'.hashCode & 0x7FFFFFFF;

  static Future<AndroidScheduleMode> _androidScheduleMode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final canExact = await android.canScheduleExactNotifications();
      if (canExact == true) return AndroidScheduleMode.exactAllowWhileIdle;
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        'aletheia_reminders',
        'Reminders',
        channelDescription:
            'Birthday and follow-up reminders from your Aletheia archive.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  static Future<void> scheduleOneOff({
    required String reminderId,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) async {
    if (!when.isAfter(DateTime.now())) return;
    try {
      await requestPermissions();
      final scheduled = tz.TZDateTime.from(when.toUtc(), tz.UTC);
      final mode = await _androidScheduleMode();
      await _plugin.zonedSchedule(
        id: notificationIdFor(reminderId),
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: _details(),
        androidScheduleMode: mode,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to schedule reminder notification: $e');
    }
  }

  static Future<void> scheduleAnnualBirthday({
    required String reminderId,
    required String title,
    required String body,
    required int month,
    required int day,
    int hour = 9,
    int minute = 0,
    String? payload,
  }) async {
    try {
      await requestPermissions();
      final now = DateTime.now();
      var next = DateTime(now.year, month, day, hour, minute);
      if (!next.isAfter(now)) {
        next = DateTime(now.year + 1, month, day, hour, minute);
      }
      final scheduled = tz.TZDateTime.from(next.toUtc(), tz.UTC);
      final mode = await _androidScheduleMode();
      await _plugin.zonedSchedule(
        id: notificationIdFor(reminderId),
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: _details(),
        androidScheduleMode: mode,
        matchDateTimeComponents: DateTimeComponents.dateAndTime,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to schedule birthday notification: $e');
    }
  }

  static Future<void> cancelReminder(String reminderId) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: notificationIdFor(reminderId));
    } catch (e) {
      debugPrint('Failed to cancel reminder notification: $e');
    }
  }
}
