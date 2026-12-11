import 'package:aletheia_dev/core/services/notification_service.dart';

/// Abstraction over on-device notification scheduling so repositories remain
/// testable without platform channels.
abstract class ReminderScheduler {
  Future<void> scheduleOneOff({
    required String reminderId,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  });

  Future<void> scheduleAnnualBirthday({
    required String reminderId,
    required String title,
    required String body,
    required int month,
    required int day,
    String? payload,
  });

  Future<void> cancel(String reminderId);
}

class LocalNotificationScheduler implements ReminderScheduler {
  const LocalNotificationScheduler();

  @override
  Future<void> scheduleOneOff({
    required String reminderId,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) {
    return NotificationService.scheduleOneOff(
      reminderId: reminderId,
      title: title,
      body: body,
      when: when,
      payload: payload,
    );
  }

  @override
  Future<void> scheduleAnnualBirthday({
    required String reminderId,
    required String title,
    required String body,
    required int month,
    required int day,
    String? payload,
  }) {
    return NotificationService.scheduleAnnualBirthday(
      reminderId: reminderId,
      title: title,
      body: body,
      month: month,
      day: day,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(String reminderId) {
    return NotificationService.cancelReminder(reminderId);
  }
}
