import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/repositories/reminders_repository.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';

/// Repository managing private People records, their tags, and associated memories.
class PeopleRepository {
  PeopleRepository(
    this._db,
    this._mediaService, [
    RemindersRepository? remindersRepo,
  ]) : _remindersRepo = remindersRepo ?? RemindersRepository(_db);

  final AppDatabase _db;
  final LocalMediaService _mediaService;
  final RemindersRepository _remindersRepo;
  final Uuid _uuid = const Uuid();

  /// Watches all people with their tags, sorted favorites first then by name.
  Stream<List<PersonWithTags>> watchPeople({
    String query = '',
    String? tagId,
    bool favoritesOnly = false,
  }) {
    late final StreamController<List<PersonWithTags>> controller;
    final subscriptions = <StreamSubscription<dynamic>>[];

    Future<void> emit() async {
      if (controller.isClosed) return;
      final peopleList = await (_db.select(_db.people)
            ..orderBy([
              (p) => OrderingTerm.desc(p.isFavorite),
              (p) => OrderingTerm.asc(p.name.lower()),
            ]))
          .get();
      final joins = await _db.select(_db.personTags).get();
      final tags = await _db.select(_db.tags).get();
      if (!controller.isClosed) {
        controller.add(
          _combineAndFilter(
            peopleList: peopleList,
            joins: joins,
            tags: tags,
            query: query,
            tagId: tagId,
            favoritesOnly: favoritesOnly,
          ),
        );
      }
    }

    controller = StreamController<List<PersonWithTags>>(
      onListen: () {
        emit();
        subscriptions.add(_db.select(_db.people).watch().listen((_) => emit()));
        subscriptions.add(
          _db.select(_db.personTags).watch().listen((_) => emit()),
        );
        subscriptions.add(_db.select(_db.tags).watch().listen((_) => emit()));
      },
      onCancel: () async {
        for (final sub in subscriptions) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }

  /// Watches a single person with their tags.
  Stream<PersonWithTags?> watchPersonById(String personId) {
    final query = _db.select(_db.people)..where((p) => p.id.equals(personId));
    return query.watchSingleOrNull().asyncMap((person) async {
      if (person == null) return null;
      final joins = await (_db.select(_db.personTags)
            ..where((pt) => pt.personId.equals(personId)))
          .get();
      final tagIds = joins.map((j) => j.tagId).toList();
      final tags = tagIds.isEmpty
          ? <Tag>[]
          : await (_db.select(_db.tags)..where((t) => t.id.isIn(tagIds))).get();
      return PersonWithTags(person: person, tags: tags);
    });
  }

  /// Watches memories associated with [personId] (newest first).
  Stream<List<Memory>> watchMemoriesForPerson(String personId) {
    final query = _db.select(_db.memories).join([
      innerJoin(
        _db.memoryParticipants,
        _db.memoryParticipants.memoryId.equalsExp(_db.memories.id),
      ),
    ])
      ..where(_db.memoryParticipants.personId.equals(personId))
      ..orderBy([OrderingTerm.desc(_db.memories.happenedAt)]);

    return query.watch().map(
          (rows) => rows.map((row) => row.readTable(_db.memories)).toList(),
        );
  }

  Future<String> createPerson({
    required String name,
    String? details,
    int? birthdayMonth,
    int? birthdayDay,
    int? birthdayYear,
    String? sourcePhotoPath,
    bool isFavorite = false,
    List<String> tagIds = const [],
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Person name cannot be empty.');
    }

    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    String? storedPhotoPath;
    if (sourcePhotoPath != null && sourcePhotoPath.isNotEmpty) {
      storedPhotoPath = await _mediaService.saveImageFile(sourcePhotoPath);
    }

    await _db.transaction(() async {
      await _db.into(_db.people).insert(
            PeopleCompanion.insert(
              id: id,
              name: trimmedName,
              details: Value(_nullIfBlank(details)),
              birthdayMonth: Value(birthdayMonth),
              birthdayDay: Value(birthdayDay),
              birthdayYear: Value(birthdayYear),
              photoPath: Value(storedPhotoPath),
              isFavorite: Value(isFavorite),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _replacePersonTags(id, tagIds);
    });

    if (birthdayMonth != null && birthdayDay != null) {
      await _remindersRepo.upsertBirthdayReminder(
        personId: id,
        personName: trimmedName,
        month: birthdayMonth,
        day: birthdayDay,
      );
    }

    return id;
  }

  Future<void> updatePerson({
    required String id,
    required String name,
    String? details,
    int? birthdayMonth,
    int? birthdayDay,
    int? birthdayYear,
    String? newSourcePhotoPath,
    bool removePhoto = false,
    bool isFavorite = false,
    List<String> tagIds = const [],
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Person name cannot be empty.');
    }

    final existing = await (_db.select(_db.people)
          ..where((p) => p.id.equals(id)))
        .getSingleOrNull();
    if (existing == null) return;

    String? nextPhotoPath = existing.photoPath;
    if (removePhoto) {
      await _mediaService.deleteRelativeFile(existing.photoPath);
      nextPhotoPath = null;
    } else if (newSourcePhotoPath != null && newSourcePhotoPath.isNotEmpty) {
      await _mediaService.deleteRelativeFile(existing.photoPath);
      nextPhotoPath = await _mediaService.saveImageFile(newSourcePhotoPath);
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.people)..where((p) => p.id.equals(id))).write(
        PeopleCompanion(
          name: Value(trimmedName),
          details: Value(_nullIfBlank(details)),
          birthdayMonth: Value(birthdayMonth),
          birthdayDay: Value(birthdayDay),
          birthdayYear: Value(birthdayYear),
          photoPath: Value(nextPhotoPath),
          isFavorite: Value(isFavorite),
          updatedAt: Value(now),
        ),
      );
      await _replacePersonTags(id, tagIds);
    });

    if (birthdayMonth != null && birthdayDay != null) {
      await _remindersRepo.upsertBirthdayReminder(
        personId: id,
        personName: trimmedName,
        month: birthdayMonth,
        day: birthdayDay,
      );
    } else {
      await _remindersRepo.deleteBirthdayReminderForPerson(id);
    }
  }

  Future<void> toggleFavorite(String personId, bool isFavorite) async {
    await (_db.update(_db.people)..where((p) => p.id.equals(personId))).write(
      PeopleCompanion(
        isFavorite: Value(isFavorite),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> deletePerson(String personId) async {
    await _remindersRepo.deleteBirthdayReminderForPerson(personId);
    final existing = await (_db.select(_db.people)
          ..where((p) => p.id.equals(personId)))
        .getSingleOrNull();
    if (existing != null) {
      await _mediaService.deleteRelativeFile(existing.photoPath);
    }
    await (_db.delete(_db.people)..where((p) => p.id.equals(personId))).go();
  }

  Future<void> _replacePersonTags(String personId, List<String> tagIds) async {
    await (_db.delete(_db.personTags)
          ..where((pt) => pt.personId.equals(personId)))
        .go();
    for (final tagId in tagIds.toSet()) {
      await _db.into(_db.personTags).insert(
            PersonTagsCompanion.insert(personId: personId, tagId: tagId),
          );
    }
  }

  List<PersonWithTags> _combineAndFilter({
    required List<PeopleData> peopleList,
    required List<PersonTag> joins,
    required List<Tag> tags,
    required String query,
    required String? tagId,
    required bool favoritesOnly,
  }) {
    final tagById = {for (final t in tags) t.id: t};
    final tagsByPerson = <String, List<Tag>>{};
    for (final join in joins) {
      final tag = tagById[join.tagId];
      if (tag != null) {
        tagsByPerson.putIfAbsent(join.personId, () => []).add(tag);
      }
    }

    final normalizedQuery = query.trim().toLowerCase();
    return peopleList.where((p) {
      if (favoritesOnly && !p.isFavorite) return false;
      final personTags = tagsByPerson[p.id] ?? const <Tag>[];
      if (tagId != null && !personTags.any((t) => t.id == tagId)) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final inName = p.name.toLowerCase().contains(normalizedQuery);
        final inDetails =
            (p.details ?? '').toLowerCase().contains(normalizedQuery);
        final inTags = personTags
            .any((t) => t.name.toLowerCase().contains(normalizedQuery));
        if (!inName && !inDetails && !inTags) return false;
      }
      return true;
    }).map((p) {
      final personTags = List<Tag>.of(tagsByPerson[p.id] ?? const <Tag>[])
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      return PersonWithTags(person: p, tags: personTags);
    }).toList();
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
