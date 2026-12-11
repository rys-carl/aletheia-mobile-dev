import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/memories_repository.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/reminders_repository.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/data/services/backup_service.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/data/services/reminder_scheduler.dart';

class _NoopScheduler implements ReminderScheduler {
  @override
  Future<void> cancel(String reminderId) async {}

  @override
  Future<void> scheduleAnnualBirthday({
    required String reminderId,
    required String title,
    required String body,
    required int month,
    required int day,
    String? payload,
  }) async {}

  @override
  Future<void> scheduleOneOff({
    required String reminderId,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) async {}
}

void main() {
  late Directory sourceDir;
  late Directory targetDir;
  late AppDatabase sourceDb;
  late AppDatabase targetDb;
  late BackupService sourceBackup;
  late BackupService targetBackup;

  setUp(() async {
    sourceDir = await Directory.systemTemp.createTemp('aletheia_bk_src_');
    targetDir = await Directory.systemTemp.createTemp('aletheia_bk_dst_');
    sourceDb = AppDatabase(NativeDatabase.memory());
    targetDb = AppDatabase(NativeDatabase.memory());

    final scheduler = _NoopScheduler();
    final sourceMedia = LocalMediaService(documentsDirProvider: () async => sourceDir);
    final targetMedia = LocalMediaService(documentsDirProvider: () async => targetDir);

    sourceBackup = BackupService(sourceDb, sourceMedia, scheduler);
    targetBackup = BackupService(targetDb, targetMedia, scheduler);
  });

  tearDown(() async {
    await sourceDb.close();
    await targetDb.close();
    if (await sourceDir.exists()) await sourceDir.delete(recursive: true);
    if (await targetDir.exists()) await targetDir.delete(recursive: true);
  });

  test('exports and restores full archive with media into fresh database',
      () async {
    final scheduler = _NoopScheduler();
    final media = LocalMediaService(documentsDirProvider: () async => sourceDir);
    final remindersRepo = RemindersRepository(sourceDb, scheduler);
    final peopleRepo = PeopleRepository(sourceDb, media, remindersRepo);
    final memoriesRepo = MemoriesRepository(sourceDb, media, remindersRepo);
    final tagsRepo = TagsRepository(sourceDb);

    final tag = await tagsRepo.createTag(
      name: 'Travel',
      colorValue: TagsRepository.presetColors.first,
    );
    final personId = await peopleRepo.createPerson(
      name: 'Liam',
      birthdayMonth: 8,
      birthdayDay: 3,
      tagIds: [tag.id],
    );

    final samplePhoto = File(p.join(sourceDir.path, 'trip.jpg'));
    await samplePhoto.writeAsBytes([10, 20, 30, 40]);

    await memoriesRepo.createMemory(
      note: 'Sunset hike',
      happenedAt: DateTime(2026, 10, 1, 18, 0),
      participantIds: [personId],
      tagIds: [tag.id],
      sourcePhotoPaths: [samplePhoto.path],
    );

    final export = await sourceBackup.exportArchiveBytes();
    expect(export.peopleCount, 1);
    expect(export.memoriesCount, 1);
    expect(export.mediaCount, 1);

    final preview = targetBackup.inspectBackup(export.zipBytes);
    expect(preview.formatVersion, 1);
    expect(preview.mediaFoundCount, 1);
    expect(preview.mediaMissingCount, 0);

    final importResult = await targetBackup.importBackup(
      export.zipBytes,
      mode: BackupImportMode.replaceAll,
    );
    expect(importResult.peopleImported, 1);
    expect(importResult.memoriesImported, 1);
    expect(importResult.mediaRestored, 1);
    expect(importResult.mediaMissing, 0);

    final restoredMemories = await targetDb.select(targetDb.memories).get();
    final restoredPhotos = await targetDb.select(targetDb.memoryPhotos).get();
    expect(restoredMemories.single.note, 'Sunset hike');

    final targetMedia =
        LocalMediaService(documentsDirProvider: () async => targetDir);
    final restoredPath =
        await targetMedia.resolvePath(restoredPhotos.single.relativePath);
    expect(File(restoredPath).existsSync(), isTrue);
  });

  test('restores records safely when media/ directory is absent', () async {
    final media = LocalMediaService(documentsDirProvider: () async => sourceDir);
    final memoriesRepo = MemoriesRepository(sourceDb, media, RemindersRepository(sourceDb, _NoopScheduler()));
    final samplePhoto = File(p.join(sourceDir.path, 'missing.jpg'));
    await samplePhoto.writeAsBytes([1, 2, 3]);
    await memoriesRepo.createMemory(
      note: 'Memory with missing photo',
      happenedAt: DateTime(2026, 11, 1),
      sourcePhotoPaths: [samplePhoto.path],
    );

    final export = await sourceBackup.exportArchiveBytes();

    // Strip all media/* files from the zip.
    final originalArchive = ZipDecoder().decodeBytes(export.zipBytes);
    final strippedArchive = Archive();
    for (final f in originalArchive.files) {
      if (!f.name.startsWith('media/')) {
        strippedArchive.addFile(f);
      }
    }
    final strippedBytes = Uint8List.fromList(ZipEncoder().encode(strippedArchive));

    final preview = targetBackup.inspectBackup(strippedBytes);
    expect(preview.mediaFoundCount, 0);
    expect(preview.mediaMissingCount, 1);

    final result = await targetBackup.importBackup(
      strippedBytes,
      mode: BackupImportMode.replaceAll,
    );
    expect(result.memoriesImported, 1);
    expect(result.mediaRestored, 0);
    expect(result.mediaMissing, 1);
    expect((await targetDb.select(targetDb.memories).get()).single.note,
        'Memory with missing photo');
  });

  test('rejects invalid backup without corrupting existing data', () async {
    final media = LocalMediaService(documentsDirProvider: () async => targetDir);
    final peopleRepo = PeopleRepository(
      targetDb,
      media,
      RemindersRepository(targetDb, _NoopScheduler()),
    );
    await peopleRepo.createPerson(name: 'Existing Person');

    expect(
      () => targetBackup.importBackup(
        Uint8List.fromList([1, 2, 3, 4, 5]),
        mode: BackupImportMode.replaceAll,
      ),
      throwsA(isA<BackupFormatException>()),
    );

    final existing = await targetDb.select(targetDb.people).get();
    expect(existing.single.name, 'Existing Person');
  });
}
