import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late PeopleRepository peopleRepo;
  late TagsRepository tagsRepo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('aletheia_people_test_');
    final mediaService = LocalMediaService(
      documentsDirProvider: () async => tempDir,
    );
    peopleRepo = PeopleRepository(db, mediaService);
    tagsRepo = TagsRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('manages people, favorites, tags, search, and associated memories',
      () async {
    final friendsTag = await tagsRepo.createTag(
      name: 'Friends',
      colorValue: TagsRepository.presetColors.first,
    );
    final familyTag = await tagsRepo.createTag(
      name: 'Family',
      colorValue: TagsRepository.presetColors[2],
    );

    final aliceId = await peopleRepo.createPerson(
      name: 'Alice Chen',
      details: 'Met at pottery class',
      birthdayMonth: 4,
      birthdayDay: 12,
      isFavorite: true,
      tagIds: [friendsTag.id],
    );

    final bobId = await peopleRepo.createPerson(
      name: 'Bob Chen',
      details: 'Cousin',
      isFavorite: false,
      tagIds: [familyTag.id],
    );

    // Both people exist without any associated memories.
    final all = await peopleRepo.watchPeople().first;
    expect(all.length, 2);
    expect(all.first.name, 'Alice Chen'); // Favorite sorted first.
    expect(all.first.tags.single.name, 'Friends');

    // Filter by tag.
    final familyOnly = await peopleRepo.watchPeople(tagId: familyTag.id).first;
    expect(familyOnly.map((p) => p.id), [bobId]);

    // Filter by favorites.
    final favsOnly = await peopleRepo.watchPeople(favoritesOnly: true).first;
    expect(favsOnly.map((p) => p.id), [aliceId]);

    // Search by details.
    final potterySearch = await peopleRepo.watchPeople(query: 'pottery').first;
    expect(potterySearch.map((p) => p.id), [aliceId]);

    // Associated memories stream updates when a memory links to Alice.
    final now = DateTime.utc(2026, 12, 11);
    await db.into(db.memories).insert(
          MemoriesCompanion.insert(
            id: 'mem-1',
            note: 'Ceramics workshop',
            happenedAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db.into(db.memoryParticipants).insert(
          MemoryParticipantsCompanion.insert(
            memoryId: 'mem-1',
            personId: aliceId,
          ),
        );

    final aliceMemories = await peopleRepo.watchMemoriesForPerson(aliceId).first;
    expect(aliceMemories.single.note, 'Ceramics workshop');

    // Update and delete Bob.
    await peopleRepo.updatePerson(
      id: bobId,
      name: 'Robert Chen',
      isFavorite: true,
      tagIds: [familyTag.id, friendsTag.id],
    );
    final updatedBob = await peopleRepo.watchPersonById(bobId).first;
    expect(updatedBob?.name, 'Robert Chen');
    expect(updatedBob?.tags.length, 2);

    await peopleRepo.deletePerson(bobId);
    final afterDelete = await peopleRepo.watchPersonById(bobId).first;
    expect(afterDelete, isNull);
  });
}
