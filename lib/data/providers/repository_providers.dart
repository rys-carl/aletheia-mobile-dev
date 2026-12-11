import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/data/providers/database_providers.dart';
import 'package:aletheia_dev/data/repositories/memories_repository.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/reminders_repository.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/data/services/backup_service.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/data/services/location_service.dart';
import 'package:aletheia_dev/data/services/reminder_scheduler.dart';
import 'package:aletheia_dev/domain/models/memory_detail.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';

final localMediaServiceProvider = Provider<LocalMediaService>((ref) {
  return LocalMediaService();
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final tagsRepositoryProvider = Provider<TagsRepository>((ref) {
  return TagsRepository(ref.watch(appDatabaseProvider));
});

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return const LocalNotificationScheduler();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(localMediaServiceProvider),
    ref.watch(reminderSchedulerProvider),
  );
});

final remindersRepositoryProvider = Provider<RemindersRepository>((ref) {
  return RemindersRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(reminderSchedulerProvider),
  );
});

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) {
  return PeopleRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(localMediaServiceProvider),
    ref.watch(remindersRepositoryProvider),
  );
});

final memoriesRepositoryProvider = Provider<MemoriesRepository>((ref) {
  return MemoriesRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(localMediaServiceProvider),
    ref.watch(remindersRepositoryProvider),
  );
});

final allTagsProvider = StreamProvider((ref) {
  return ref.watch(tagsRepositoryProvider).watchAllTags();
});

final allPeopleProvider = StreamProvider<List<PersonWithTags>>((ref) {
  return ref.watch(peopleRepositoryProvider).watchPeople();
});

final personByIdProvider =
    StreamProvider.family<PersonWithTags?, String>((ref, personId) {
  return ref.watch(peopleRepositoryProvider).watchPersonById(personId);
});

final personMemoriesProvider = StreamProvider.family((ref, String personId) {
  return ref.watch(peopleRepositoryProvider).watchMemoriesForPerson(personId);
});

final allMemoriesProvider = StreamProvider<List<MemoryDetail>>((ref) {
  return ref.watch(memoriesRepositoryProvider).watchAllMemories();
});

final memoryByIdProvider =
    StreamProvider.family<MemoryDetail?, String>((ref, memoryId) {
  return ref.watch(memoriesRepositoryProvider).watchMemoryById(memoryId);
});

final activeRemindersProvider = StreamProvider((ref) {
  return ref.watch(remindersRepositoryProvider).watchActiveReminders();
});
