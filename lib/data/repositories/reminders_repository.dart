import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/services/reminder_scheduler.dart';

/// Repository managing birthday and follow-up reminders and their on-device
/// local notifications.
class RemindersRepository {
  RemindersRepository(
    this._db, [
    ReminderScheduler? scheduler,
  ]) : _scheduler = scheduler ?? const LocalNotificationScheduler();

  final AppDatabase _db;
  final ReminderScheduler _scheduler;
  final Uuid _uuid = const Uuid();

  /// Watches all non-dismissed reminders ordered by [remindAt] ascending.
  Stream<List<Reminder>> watchActiveReminders() {
    return (_db.select(_db.reminders)
          ..where((r) => r.isDismissed.equals(false))
          ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
        .watch();
  }

  Future<String> createFollowUpReminder({
    required String title,
    String? notes,
    required DateTime remindAt,
    String? memoryId,
    String? personId,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Reminder title cannot be empty.');
    }

    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    final trimmedNotes = _nullIfBlank(notes);

    await _db.into(_db.reminders).insert(
          RemindersCompanion.insert(
            id: id,
            title: trimmed,
            notes: Value(trimmedNotes),
            remindAt: remindAt.toUtc(),
            kind: 'follow_up',
            memoryId: Value(memoryId),
            personId: Value(personId),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await _scheduler.scheduleOneOff(
      reminderId: id,
      title: trimmed,
      body: trimmedNotes ?? 'Tap to open in Aletheia',
      when: remindAt.toLocal(),
      payload: memoryId != null
          ? 'memory:$memoryId'
          : (personId != null ? 'person:$personId' : null),
    );

    return id;
  }

  Future<void> updateReminder({
    required String id,
    required String title,
    String? notes,
    required DateTime remindAt,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Reminder title cannot be empty.');
    }

    final existing = await (_db.select(_db.reminders)
          ..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    if (existing == null) return;

    final trimmedNotes = _nullIfBlank(notes);
    final now = DateTime.now().toUtc();

    await (_db.update(_db.reminders)..where((r) => r.id.equals(id))).write(
      RemindersCompanion(
        title: Value(trimmed),
        notes: Value(trimmedNotes),
        remindAt: Value(remindAt.toUtc()),
        isDismissed: const Value(false),
        updatedAt: Value(now),
      ),
    );

    await _scheduler.cancel(id);
    if (existing.isRecurringAnnual) {
      final local = remindAt.toLocal();
      await _scheduler.scheduleAnnualBirthday(
        reminderId: id,
        title: trimmed,
        body: trimmedNotes ?? 'Tap to view in Aletheia',
        month: local.month,
        day: local.day,
        payload:
            existing.personId != null ? 'person:${existing.personId}' : null,
      );
    } else {
      await _scheduler.scheduleOneOff(
        reminderId: id,
        title: trimmed,
        body: trimmedNotes ?? 'Tap to open in Aletheia',
        when: remindAt.toLocal(),
        payload: existing.memoryId != null
            ? 'memory:${existing.memoryId}'
            : (existing.personId != null
                ? 'person:${existing.personId}'
                : null),
      );
    }
  }

  /// Creates or updates the annual recurring birthday reminder for [personId].
  Future<void> upsertBirthdayReminder({
    required String personId,
    required String personName,
    required int month,
    required int day,
  }) async {
    final now = DateTime.now();
    var next = DateTime(now.year, month, day, 9, 0);
    if (!next.isAfter(now)) {
      next = DateTime(now.year + 1, month, day, 9, 0);
    }

    final title = "$personName's birthday";
    final existing = await (_db.select(_db.reminders)
          ..where(
            (r) => r.personId.equals(personId) & r.kind.equals('birthday'),
          ))
        .getSingleOrNull();

    late final String reminderId;
    if (existing != null) {
      reminderId = existing.id;
      await (_db.update(_db.reminders)
            ..where((r) => r.id.equals(existing.id)))
          .write(
        RemindersCompanion(
          title: Value(title),
          remindAt: Value(next.toUtc()),
          isRecurringAnnual: const Value(true),
          isDismissed: const Value(false),
          updatedAt: Value(now.toUtc()),
        ),
      );
      await _scheduler.cancel(reminderId);
    } else {
      reminderId = _uuid.v4();
      await _db.into(_db.reminders).insert(
            RemindersCompanion.insert(
              id: reminderId,
              title: title,
              remindAt: next.toUtc(),
              kind: 'birthday',
              isRecurringAnnual: const Value(true),
              personId: Value(personId),
              createdAt: now.toUtc(),
              updatedAt: now.toUtc(),
            ),
          );
    }

    await _scheduler.scheduleAnnualBirthday(
      reminderId: reminderId,
      title: title,
      body: 'Remember to reach out or capture a memory.',
      month: month,
      day: day,
      payload: 'person:$personId',
    );
  }

  Future<void> deleteBirthdayReminderForPerson(String personId) async {
    final existing = await (_db.select(_db.reminders)
          ..where(
            (r) => r.personId.equals(personId) & r.kind.equals('birthday'),
          ))
        .get();
    for (final r in existing) {
      await _scheduler.cancel(r.id);
    }
    await (_db.delete(_db.reminders)
          ..where(
            (r) => r.personId.equals(personId) & r.kind.equals('birthday'),
          ))
        .go();
  }

  Future<void> dismissReminder(String id) async {
    await (_db.update(_db.reminders)..where((r) => r.id.equals(id))).write(
      RemindersCompanion(
        isDismissed: const Value(true),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await _scheduler.cancel(id);
  }

  Future<void> deleteReminder(String id) async {
    await _scheduler.cancel(id);
    await (_db.delete(_db.reminders)..where((r) => r.id.equals(id))).go();
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
