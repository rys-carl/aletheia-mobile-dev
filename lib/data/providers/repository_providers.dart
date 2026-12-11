import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/data/providers/database_providers.dart';
import 'package:aletheia_dev/data/repositories/people_repository.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';

final localMediaServiceProvider = Provider<LocalMediaService>((ref) {
  return LocalMediaService();
});

final tagsRepositoryProvider = Provider<TagsRepository>((ref) {
  return TagsRepository(ref.watch(appDatabaseProvider));
});

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) {
  return PeopleRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(localMediaServiceProvider),
  );
});

final allTagsProvider = StreamProvider((ref) {
  return ref.watch(tagsRepositoryProvider).watchAllTags();
});

final personByIdProvider =
    StreamProvider.family<PersonWithTags?, String>((ref, personId) {
  return ref.watch(peopleRepositoryProvider).watchPersonById(personId);
});

final personMemoriesProvider = StreamProvider.family((ref, String personId) {
  return ref.watch(peopleRepositoryProvider).watchMemoriesForPerson(personId);
});
