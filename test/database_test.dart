import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aletheia_dev/data/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('writes and reads people, memories, tags, participants, and reminders',
      () async {
    final now = DateTime.utc(2026, 12, 11, 9, 0);

    await db.into(db.people).insert(
          PeopleCompanion.insert(
            id: 'person-1',
            name: 'Elena',
            details: const Value('Met at the bookshop'),
            birthdayMonth: const Value(5),
            birthdayDay: const Value(14),
            isFavorite: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await db.into(db.memories).insert(
          MemoriesCompanion.insert(
            id: 'mem-1',
            note: 'Coffee and catch-up',
            happenedAt: now,
            locationName: const Value('Kyoto Cafe'),
            latitude: const Value(35.0116),
            longitude: const Value(135.7681),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await db.into(db.memoryParticipants).insert(
          MemoryParticipantsCompanion.insert(
            memoryId: 'mem-1',
            personId: 'person-1',
          ),
        );

    await db.into(db.tags).insert(
          TagsCompanion.insert(
            id: 'tag-1',
            name: 'Friends',
            colorValue: 0xFF2B4D4D,
            createdAt: now,
          ),
        );

    await db.into(db.personTags).insert(
          PersonTagsCompanion.insert(
            personId: 'person-1',
            tagId: 'tag-1',
          ),
        );

    await db.into(db.reminders).insert(
          RemindersCompanion.insert(
            id: 'rem-1',
            title: "Elena's birthday",
            remindAt: DateTime.utc(2027, 5, 14, 9, 0),
            kind: 'birthday',
            isRecurringAnnual: const Value(true),
            personId: const Value('person-1'),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final people = await db.select(db.people).get();
    final memories = await db.select(db.memories).get();
    final participants = await db.select(db.memoryParticipants).get();
    final reminders = await db.select(db.reminders).get();

    expect(people.single.name, 'Elena');
    expect(people.single.isFavorite, isTrue);
    expect(memories.single.note, 'Coffee and catch-up');
    expect(memories.single.latitude, 35.0116);
    expect(participants.single.personId, 'person-1');
    expect(reminders.single.isRecurringAnnual, isTrue);

    // Deleting the memory cascades to memory_participants.
    await (db.delete(db.memories)..where((m) => m.id.equals('mem-1'))).go();
    final remainingParticipants = await db.select(db.memoryParticipants).get();
    expect(remainingParticipants, isEmpty);
  });
}
