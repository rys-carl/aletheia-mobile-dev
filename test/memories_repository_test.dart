import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/memories_repository.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late LocalMediaService mediaService;
  late MemoriesRepository memoriesRepo;
  late PeopleRepository peopleRepo;
  late TagsRepository tagsRepo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('aletheia_memories_test_');
    mediaService = LocalMediaService(
      documentsDirProvider: () async => tempDir,
    );
    memoriesRepo = MemoriesRepository(db, mediaService);
    peopleRepo = PeopleRepository(db, mediaService);
    tagsRepo = TagsRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('saves note-only memory without participants or optional fields',
      () async {
    final now = DateTime.now();
    final id = await memoriesRepo.createMemory(
      note: 'Quiet walk in the rain.',
      happenedAt: now,
    );

    final detail = await memoriesRepo.watchMemoryById(id).first;
    expect(detail, isNotNull);
    expect(detail!.note, 'Quiet walk in the rain.');
    expect(detail.participants, isEmpty);
    expect(detail.tags, isEmpty);
    expect(detail.photos, isEmpty);
    expect(detail.reminders, isEmpty);
  });

  test('saves, updates, and deletes memory with participants, tags, gps, photo, and reminder',
      () async {
    final aliceId = await peopleRepo.createPerson(name: 'Alice');
    final bobId = await peopleRepo.createPerson(name: 'Bob');
    final tripTag = await tagsRepo.createTag(
      name: 'Travel',
      colorValue: TagsRepository.presetColors.first,
    );

    final samplePhoto = File(p.join(tempDir.path, 'sample.jpg'));
    await samplePhoto.writeAsBytes([1, 2, 3, 4]);

    final happenedAt = DateTime(2026, 12, 11, 10, 30);
    final remindAt = DateTime(2026, 12, 15, 9, 0);

    final id = await memoriesRepo.createMemory(
      note: 'Day trip to the coast',
      happenedAt: happenedAt,
      memoryType: 'Trip',
      locationName: 'Kamakura',
      latitude: 35.3192,
      longitude: 139.5467,
      participantIds: [aliceId, bobId],
      tagIds: [tripTag.id],
      sourcePhotoPaths: [samplePhoto.path],
      followUpRemindAt: remindAt,
      followUpTitle: 'Send photos to Alice & Bob',
    );

    final created = await memoriesRepo.watchMemoryById(id).first;
    expect(created, isNotNull);
    expect(created!.participants.map((p) => p.name), ['Alice', 'Bob']);
    expect(created.tags.single.name, 'Travel');
    expect(created.memory.locationName, 'Kamakura');
    expect(created.memory.latitude, 35.3192);
    expect(created.photos.length, 1);
    expect(created.reminders.single.title, 'Send photos to Alice & Bob');

    final storedPhotoPath =
        await mediaService.resolvePath(created.photos.single.relativePath);
    expect(File(storedPhotoPath).existsSync(), isTrue);

    // Update: keep only Alice and clear reminder.
    await memoriesRepo.updateMemory(
      id: id,
      note: 'Day trip to Kamakura',
      happenedAt: happenedAt,
      participantIds: [aliceId],
      tagIds: [tripTag.id],
      clearFollowUp: true,
    );

    final updated = await memoriesRepo.watchMemoryById(id).first;
    expect(updated!.note, 'Day trip to Kamakura');
    expect(updated.participants.map((p) => p.id), [aliceId]);
    expect(updated.reminders, isEmpty);

    // Delete memory: cascades rows and removes stored photo file.
    await memoriesRepo.deleteMemory(id);
    final afterDelete = await memoriesRepo.watchMemoryById(id).first;
    expect(afterDelete, isNull);
    expect(File(storedPhotoPath).existsSync(), isFalse);
  });
}
