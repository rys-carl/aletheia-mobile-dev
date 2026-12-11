import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/domain/models/memory_detail.dart';

/// Repository managing Memories and their participants, tags, local photos,
/// and linked follow-up reminders.
class MemoriesRepository {
  MemoriesRepository(this._db, this._mediaService);

  final AppDatabase _db;
  final LocalMediaService _mediaService;
  final Uuid _uuid = const Uuid();

  static const List<String> defaultMemoryTypes = [
    'Moment',
    'Trip',
    'Milestone',
    'Gathering',
    'Note',
  ];

  /// Watches all memories (newest first) with their hydrated relations.
  Stream<List<MemoryDetail>> watchAllMemories() {
    late final StreamController<List<MemoryDetail>> controller;
    final subs = <StreamSubscription<dynamic>>[];

    Future<void> emit() async {
      if (controller.isClosed) return;
      final details = await _fetchAllDetails();
      if (!controller.isClosed) controller.add(details);
    }

    controller = StreamController<List<MemoryDetail>>(
      onListen: () {
        emit();
        subs.add(_db.select(_db.memories).watch().listen((_) => emit()));
        subs.add(
          _db.select(_db.memoryParticipants).watch().listen((_) => emit()),
        );
        subs.add(_db.select(_db.memoryTags).watch().listen((_) => emit()));
        subs.add(_db.select(_db.memoryPhotos).watch().listen((_) => emit()));
        subs.add(_db.select(_db.people).watch().listen((_) => emit()));
        subs.add(_db.select(_db.tags).watch().listen((_) => emit()));
        subs.add(_db.select(_db.reminders).watch().listen((_) => emit()));
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );

    return controller.stream;
  }

  /// Watches a single memory by [memoryId] with its hydrated relations.
  Stream<MemoryDetail?> watchMemoryById(String memoryId) {
    return watchAllMemories().map((list) {
      for (final item in list) {
        if (item.id == memoryId) return item;
      }
      return null;
    });
  }

  Future<String> createMemory({
    required String note,
    required DateTime happenedAt,
    String? memoryType,
    String? locationName,
    double? latitude,
    double? longitude,
    List<String> participantIds = const [],
    List<String> tagIds = const [],
    List<String> sourcePhotoPaths = const [],
    DateTime? followUpRemindAt,
    String? followUpTitle,
  }) async {
    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) {
      throw ArgumentError('Memory note cannot be empty.');
    }

    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final savedPhotos = <String>[];
    for (final src in sourcePhotoPaths) {
      savedPhotos.add(await _mediaService.saveImageFile(src));
    }

    await _db.transaction(() async {
      await _db.into(_db.memories).insert(
            MemoriesCompanion.insert(
              id: id,
              note: trimmedNote,
              happenedAt: happenedAt.toUtc(),
              memoryType: Value(_nullIfBlank(memoryType)),
              locationName: Value(_nullIfBlank(locationName)),
              latitude: Value(latitude),
              longitude: Value(longitude),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await _replaceParticipants(id, participantIds);
      await _replaceTags(id, tagIds);

      for (var i = 0; i < savedPhotos.length; i++) {
        await _db.into(_db.memoryPhotos).insert(
              MemoryPhotosCompanion.insert(
                id: _uuid.v4(),
                memoryId: id,
                relativePath: savedPhotos[i],
                sortOrder: Value(i),
                createdAt: now,
              ),
            );
      }

      if (followUpRemindAt != null) {
        await _db.into(_db.reminders).insert(
              RemindersCompanion.insert(
                id: _uuid.v4(),
                title: _nullIfBlank(followUpTitle) ?? 'Follow up on memory',
                notes: Value(trimmedNote),
                remindAt: followUpRemindAt.toUtc(),
                kind: 'follow_up',
                memoryId: Value(id),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    });

    return id;
  }

  Future<void> updateMemory({
    required String id,
    required String note,
    required DateTime happenedAt,
    String? memoryType,
    String? locationName,
    double? latitude,
    double? longitude,
    List<String> participantIds = const [],
    List<String> tagIds = const [],
    List<String> newSourcePhotoPaths = const [],
    List<String> removedPhotoIds = const [],
    DateTime? followUpRemindAt,
    String? followUpTitle,
    bool clearFollowUp = false,
  }) async {
    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) {
      throw ArgumentError('Memory note cannot be empty.');
    }

    final existingPhotos = await (_db.select(_db.memoryPhotos)
          ..where((p) => p.memoryId.equals(id)))
        .get();

    for (final photo in existingPhotos) {
      if (removedPhotoIds.contains(photo.id)) {
        await _mediaService.deleteRelativeFile(photo.relativePath);
      }
    }

    final addedPaths = <String>[];
    for (final src in newSourcePhotoPaths) {
      addedPaths.add(await _mediaService.saveImageFile(src));
    }

    final now = DateTime.now().toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.memories)..where((m) => m.id.equals(id))).write(
        MemoriesCompanion(
          note: Value(trimmedNote),
          happenedAt: Value(happenedAt.toUtc()),
          memoryType: Value(_nullIfBlank(memoryType)),
          locationName: Value(_nullIfBlank(locationName)),
          latitude: Value(latitude),
          longitude: Value(longitude),
          updatedAt: Value(now),
        ),
      );

      await _replaceParticipants(id, participantIds);
      await _replaceTags(id, tagIds);

      if (removedPhotoIds.isNotEmpty) {
        await (_db.delete(_db.memoryPhotos)
              ..where((p) => p.id.isIn(removedPhotoIds)))
            .go();
      }

      final remainingCount =
          existingPhotos.length - removedPhotoIds.length;
      for (var i = 0; i < addedPaths.length; i++) {
        await _db.into(_db.memoryPhotos).insert(
              MemoryPhotosCompanion.insert(
                id: _uuid.v4(),
                memoryId: id,
                relativePath: addedPaths[i],
                sortOrder: Value(remainingCount + i),
                createdAt: now,
              ),
            );
      }

      if (clearFollowUp) {
        await (_db.delete(_db.reminders)
              ..where(
                (r) => r.memoryId.equals(id) & r.kind.equals('follow_up'),
              ))
            .go();
      } else if (followUpRemindAt != null) {
        final existingReminder = await (_db.select(_db.reminders)
              ..where(
                (r) => r.memoryId.equals(id) & r.kind.equals('follow_up'),
              ))
            .getSingleOrNull();
        final title = _nullIfBlank(followUpTitle) ?? 'Follow up on memory';
        if (existingReminder != null) {
          await (_db.update(_db.reminders)
                ..where((r) => r.id.equals(existingReminder.id)))
              .write(
            RemindersCompanion(
              title: Value(title),
              notes: Value(trimmedNote),
              remindAt: Value(followUpRemindAt.toUtc()),
              isDismissed: const Value(false),
              updatedAt: Value(now),
            ),
          );
        } else {
          await _db.into(_db.reminders).insert(
                RemindersCompanion.insert(
                  id: _uuid.v4(),
                  title: title,
                  notes: Value(trimmedNote),
                  remindAt: followUpRemindAt.toUtc(),
                  kind: 'follow_up',
                  memoryId: Value(id),
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
      }
    });
  }

  Future<void> deleteMemory(String memoryId) async {
    final photos = await (_db.select(_db.memoryPhotos)
          ..where((p) => p.memoryId.equals(memoryId)))
        .get();
    for (final photo in photos) {
      await _mediaService.deleteRelativeFile(photo.relativePath);
    }
    await (_db.delete(_db.memories)..where((m) => m.id.equals(memoryId))).go();
  }

  Future<void> _replaceParticipants(
    String memoryId,
    List<String> personIds,
  ) async {
    await (_db.delete(_db.memoryParticipants)
          ..where((mp) => mp.memoryId.equals(memoryId)))
        .go();
    for (final personId in personIds.toSet()) {
      await _db.into(_db.memoryParticipants).insert(
            MemoryParticipantsCompanion.insert(
              memoryId: memoryId,
              personId: personId,
            ),
          );
    }
  }

  Future<void> _replaceTags(String memoryId, List<String> tagIds) async {
    await (_db.delete(_db.memoryTags)
          ..where((mt) => mt.memoryId.equals(memoryId)))
        .go();
    for (final tagId in tagIds.toSet()) {
      await _db.into(_db.memoryTags).insert(
            MemoryTagsCompanion.insert(memoryId: memoryId, tagId: tagId),
          );
    }
  }

  Future<List<MemoryDetail>> _fetchAllDetails() async {
    final memories = await (_db.select(_db.memories)
          ..orderBy([(m) => OrderingTerm.desc(m.happenedAt)]))
        .get();
    if (memories.isEmpty) return const [];

    final people = await _db.select(_db.people).get();
    final personById = {for (final p in people) p.id: p};
    final participantJoins = await _db.select(_db.memoryParticipants).get();

    final tags = await _db.select(_db.tags).get();
    final tagById = {for (final t in tags) t.id: t};
    final tagJoins = await _db.select(_db.memoryTags).get();

    final photos = await (_db.select(_db.memoryPhotos)
          ..orderBy([(p) => OrderingTerm.asc(p.sortOrder)]))
        .get();
    final reminders = await _db.select(_db.reminders).get();

    final participantsByMemory = <String, List<PeopleData>>{};
    for (final join in participantJoins) {
      final person = personById[join.personId];
      if (person != null) {
        participantsByMemory.putIfAbsent(join.memoryId, () => []).add(person);
      }
    }

    final tagsByMemory = <String, List<Tag>>{};
    for (final join in tagJoins) {
      final tag = tagById[join.tagId];
      if (tag != null) {
        tagsByMemory.putIfAbsent(join.memoryId, () => []).add(tag);
      }
    }

    final photosByMemory = <String, List<MemoryPhoto>>{};
    for (final photo in photos) {
      photosByMemory.putIfAbsent(photo.memoryId, () => []).add(photo);
    }

    final remindersByMemory = <String, List<Reminder>>{};
    for (final r in reminders) {
      final mid = r.memoryId;
      if (mid != null) {
        remindersByMemory.putIfAbsent(mid, () => []).add(r);
      }
    }

    return memories.map((m) {
      final pList = List<PeopleData>.of(
        participantsByMemory[m.id] ?? const <PeopleData>[],
      )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final tList = List<Tag>.of(tagsByMemory[m.id] ?? const <Tag>[])
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return MemoryDetail(
        memory: m,
        participants: pList,
        tags: tList,
        photos: photosByMemory[m.id] ?? const <MemoryPhoto>[],
        reminders: remindersByMemory[m.id] ?? const <Reminder>[],
      );
    }).toList();
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
