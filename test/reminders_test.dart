import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/reminders_repository.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/data/services/reminder_scheduler.dart';

class _FakeScheduler implements ReminderScheduler {
  final List<String> scheduledOneOff = [];
  final List<String> scheduledBirthdays = [];
  final List<String> cancelled = [];

  @override
  Future<void> scheduleOneOff({
    required String reminderId,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) async {
    scheduledOneOff.add('$reminderId:$title');
  }

  @override
  Future<void> scheduleAnnualBirthday({
    required String reminderId,
    required String title,
    required String body,
    required int month,
    required int day,
    String? payload,
  }) async {
    scheduledBirthdays.add('$reminderId:$month/$day:$title');
  }

  @override
  Future<void> cancel(String reminderId) async {
    cancelled.add(reminderId);
  }
}

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late _FakeScheduler scheduler;
  late RemindersRepository remindersRepo;
  late PeopleRepository peopleRepo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('aletheia_reminders_test_');
    scheduler = _FakeScheduler();
    remindersRepo = RemindersRepository(db, scheduler);
    peopleRepo = PeopleRepository(
      db,
      LocalMediaService(documentsDirProvider: () async => tempDir),
      remindersRepo,
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('follow-up reminder schedules, reschedules on edit, and cancels on dismiss/delete',
      () async {
    final when = DateTime.now().add(const Duration(days: 2));
    final id = await remindersRepo.createFollowUpReminder(
      title: 'Send photos',
      remindAt: when,
    );
    expect(scheduler.scheduledOneOff, ['$id:Send photos']);

    await remindersRepo.updateReminder(
      id: id,
      title: 'Send album link',
      remindAt: when.add(const Duration(days: 1)),
    );
    expect(scheduler.cancelled, [id]);
    expect(scheduler.scheduledOneOff.last, '$id:Send album link');

    await remindersRepo.dismissReminder(id);
    expect(scheduler.cancelled, [id, id]);
    expect(await remindersRepo.watchActiveReminders().first, isEmpty);

    await remindersRepo.deleteReminder(id);
    expect(scheduler.cancelled.length, 3);
  });

  test('birthday reminder syncs with person create, update, and delete',
      () async {
    final personId = await peopleRepo.createPerson(
      name: 'Maya',
      birthdayMonth: 6,
      birthdayDay: 18,
    );

    final active = await remindersRepo.watchActiveReminders().first;
    expect(active.length, 1);
    expect(active.single.isRecurringAnnual, isTrue);
    expect(scheduler.scheduledBirthdays.single, contains('6/18:Maya\'s birthday'));

    // Updating person's birthday reschedules the annual notification.
    await peopleRepo.updatePerson(
      id: personId,
      name: 'Maya Lin',
      birthdayMonth: 7,
      birthdayDay: 20,
    );
    expect(scheduler.cancelled, [active.single.id]);
    expect(
      scheduler.scheduledBirthdays.last,
      contains('7/20:Maya Lin\'s birthday'),
    );

    // Deleting person cancels and deletes the birthday reminder.
    await peopleRepo.deletePerson(personId);
    expect(scheduler.cancelled.length, 2);
    expect(await remindersRepo.watchActiveReminders().first, isEmpty);
  });
}
