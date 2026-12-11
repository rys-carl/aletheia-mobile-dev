import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/reminders_repository.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/home/home_view_model.dart';

void main() {
  test('timeOfDayGreeting returns expected greeting by hour', () {
    expect(timeOfDayGreeting(DateTime(2026, 12, 11, 8)), 'Good morning');
    expect(timeOfDayGreeting(DateTime(2026, 12, 11, 14)), 'Good afternoon');
    expect(timeOfDayGreeting(DateTime(2026, 12, 11, 20)), 'Good evening');
  });

  test('computeUpcomingBirthdays sorts and wraps across year boundary', () {
    final now = DateTime(2026, 12, 20);
    final created = DateTime.utc(2026, 1, 1);

    PeopleData makePerson(String id, String name, int? m, int? d) =>
        PeopleData(
          id: id,
          name: name,
          birthdayMonth: m,
          birthdayDay: d,
          isFavorite: false,
          createdAt: created,
          updatedAt: created,
        );

    final people = [
      PersonWithTags(person: makePerson('1', 'Far', 3, 10), tags: const []),
      PersonWithTags(person: makePerson('2', 'Jan', 1, 5), tags: const []),
      PersonWithTags(person: makePerson('3', 'Today', 12, 20), tags: const []),
      PersonWithTags(person: makePerson('4', 'None', null, null), tags: const []),
    ];

    final upcoming = computeUpcomingBirthdays(people, now: now, withinDays: 30);
    expect(upcoming.map((b) => b.person.name), ['Today', 'Jan']);
    expect(upcoming[0].isToday, isTrue);
    expect(upcoming[1].daysUntil, 16);
  });

  test('RemindersRepository watches and dismisses active reminders', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = RemindersRepository(db);
    final now = DateTime.utc(2026, 12, 11, 9, 0);

    await db.into(db.reminders).insert(
          RemindersCompanion.insert(
            id: 'r1',
            title: 'Call Sam',
            remindAt: now.add(const Duration(days: 1)),
            kind: 'follow_up',
            createdAt: now,
            updatedAt: now,
          ),
        );

    final active = await repo.watchActiveReminders().first;
    expect(active.single.id, 'r1');

    await repo.dismissReminder('r1');
    final afterDismiss = await repo.watchActiveReminders().first;
    expect(afterDismiss, isEmpty);
  });
}
