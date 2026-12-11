import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import 'package:aletheia_dev/core/config/app_config.dart';
import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/services/local_media_service.dart';
import 'package:aletheia_dev/data/services/reminder_scheduler.dart';

enum BackupImportMode {
  mergeSkipExisting,
  replaceAll,
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

class BackupPreview {
  const BackupPreview({
    required this.formatVersion,
    required this.exportedAt,
    required this.peopleCount,
    required this.memoriesCount,
    required this.tagsCount,
    required this.remindersCount,
    required this.mediaFoundCount,
    required this.mediaMissingCount,
  });

  final int formatVersion;
  final DateTime? exportedAt;
  final int peopleCount;
  final int memoriesCount;
  final int tagsCount;
  final int remindersCount;
  final int mediaFoundCount;
  final int mediaMissingCount;
}

class BackupExportResult {
  const BackupExportResult({
    required this.zipBytes,
    required this.peopleCount,
    required this.memoriesCount,
    required this.mediaCount,
  });

  final Uint8List zipBytes;
  final int peopleCount;
  final int memoriesCount;
  final int mediaCount;
}

class BackupImportResult {
  const BackupImportResult({
    required this.peopleImported,
    required this.memoriesImported,
    required this.mediaRestored,
    required this.mediaMissing,
  });

  final int peopleImported;
  final int memoriesImported;
  final int mediaRestored;
  final int mediaMissing;
}

/// Handles local, unencrypted `.zip` backup export and validated import.
class BackupService {
  BackupService(
    this._db,
    this._mediaService, [
    ReminderScheduler? scheduler,
  ]) : _scheduler = scheduler ?? const LocalNotificationScheduler();

  final AppDatabase _db;
  final LocalMediaService _mediaService;
  final ReminderScheduler _scheduler;

  Future<BackupExportResult> exportArchiveBytes() async {
    final people = await _db.select(_db.people).get();
    final memories = await _db.select(_db.memories).get();
    final memoryParticipants = await _db.select(_db.memoryParticipants).get();
    final tags = await _db.select(_db.tags).get();
    final personTags = await _db.select(_db.personTags).get();
    final memoryTags = await _db.select(_db.memoryTags).get();
    final memoryPhotos = await _db.select(_db.memoryPhotos).get();
    final reminders = await _db.select(_db.reminders).get();

    final dataMap = <String, dynamic>{
      'people': people
          .map((e) => {
                'id': e.id,
                'name': e.name,
                'details': e.details,
                'birthdayMonth': e.birthdayMonth,
                'birthdayDay': e.birthdayDay,
                'birthdayYear': e.birthdayYear,
                'photoPath': e.photoPath,
                'isFavorite': e.isFavorite,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
                'updatedAt': e.updatedAt.toUtc().toIso8601String(),
              })
          .toList(),
      'memories': memories
          .map((e) => {
                'id': e.id,
                'note': e.note,
                'happenedAt': e.happenedAt.toUtc().toIso8601String(),
                'memoryType': e.memoryType,
                'locationName': e.locationName,
                'latitude': e.latitude,
                'longitude': e.longitude,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
                'updatedAt': e.updatedAt.toUtc().toIso8601String(),
              })
          .toList(),
      'memoryParticipants': memoryParticipants
          .map((e) => {
                'memoryId': e.memoryId,
                'personId': e.personId,
              })
          .toList(),
      'tags': tags
          .map((e) => {
                'id': e.id,
                'name': e.name,
                'colorValue': e.colorValue,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
              })
          .toList(),
      'personTags': personTags
          .map((e) => {
                'personId': e.personId,
                'tagId': e.tagId,
              })
          .toList(),
      'memoryTags': memoryTags
          .map((e) => {
                'memoryId': e.memoryId,
                'tagId': e.tagId,
              })
          .toList(),
      'memoryPhotos': memoryPhotos
          .map((e) => {
                'id': e.id,
                'memoryId': e.memoryId,
                'relativePath': e.relativePath,
                'sortOrder': e.sortOrder,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
              })
          .toList(),
      'reminders': reminders
          .map((e) => {
                'id': e.id,
                'title': e.title,
                'notes': e.notes,
                'remindAt': e.remindAt.toUtc().toIso8601String(),
                'kind': e.kind,
                'isRecurringAnnual': e.isRecurringAnnual,
                'personId': e.personId,
                'memoryId': e.memoryId,
                'isDismissed': e.isDismissed,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
                'updatedAt': e.updatedAt.toUtc().toIso8601String(),
              })
          .toList(),
    };

    final dataBytes = utf8.encode(jsonEncode(dataMap));
    final dataSha256 = sha256.convert(dataBytes).toString();

    final manifestMap = <String, dynamic>{
      'appName': AppConfig.appName,
      'formatVersion': AppConfig.backupFormatVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'dataSha256': dataSha256,
      'counts': {
        'people': people.length,
        'memories': memories.length,
        'tags': tags.length,
        'reminders': reminders.length,
        'memoryPhotos': memoryPhotos.length,
      },
    };
    final manifestBytes = utf8.encode(jsonEncode(manifestMap));

    final archive = Archive()
      ..addFile(ArchiveFile('manifest.json', manifestBytes.length, manifestBytes))
      ..addFile(ArchiveFile('data.json', dataBytes.length, dataBytes));

    final mediaPaths = <String>{
      for (final pItem in people)
        if (pItem.photoPath != null && pItem.photoPath!.isNotEmpty)
          pItem.photoPath!,
      for (final photo in memoryPhotos) photo.relativePath,
    };

    var mediaCount = 0;
    for (final relPath in mediaPaths) {
      final absPath = await _mediaService.resolvePath(relPath);
      final file = File(absPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final normalized = p.posix.normalize(relPath);
        archive.addFile(ArchiveFile(normalized, bytes.length, bytes));
        mediaCount++;
      }
    }

    final encoded = ZipEncoder().encode(archive);
    return BackupExportResult(
      zipBytes: Uint8List.fromList(encoded),
      peopleCount: people.length,
      memoriesCount: memories.length,
      mediaCount: mediaCount,
    );
  }

  /// Validates a backup `.zip` and returns a summary without modifying local data.
  BackupPreview inspectBackup(Uint8List zipBytes) {
    final parsed = _parseAndValidate(zipBytes);
    return parsed.preview;
  }

  /// Validates and imports a backup `.zip`. Fails safely if invalid.
  Future<BackupImportResult> importBackup(
    Uint8List zipBytes, {
    required BackupImportMode mode,
  }) async {
    final parsed = _parseAndValidate(zipBytes);
    final data = parsed.data;

    final peopleList = _listOfMaps(data, 'people');
    final memoriesList = _listOfMaps(data, 'memories');
    final participantList = _listOfMaps(data, 'memoryParticipants');
    final tagsList = _listOfMaps(data, 'tags');
    final personTagsList = _listOfMaps(data, 'personTags');
    final memoryTagsList = _listOfMaps(data, 'memoryTags');
    final memoryPhotosList = _listOfMaps(data, 'memoryPhotos');
    final remindersList = _listOfMaps(data, 'reminders');

    // Restore available media files from the zip; skip missing ones safely.
    final docsDir = await _mediaService.getDocumentsDirectory();
    var mediaRestored = 0;
    var mediaMissing = 0;
    for (final relPath in parsed.referencedMediaPaths) {
      final normalized = p.posix.normalize(relPath);
      final archiveFile = parsed.archiveFilesByPath[normalized];
      if (archiveFile == null) {
        mediaMissing++;
        continue;
      }
      final targetPath = p.joinAll([docsDir.path, ...p.posix.split(normalized)]);
      final outFile = File(targetPath);
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(archiveFile.content as List<int>);
      mediaRestored++;
    }

    final insertMode = mode == BackupImportMode.mergeSkipExisting
        ? InsertMode.insertOrIgnore
        : InsertMode.insert;

    await _db.transaction(() async {
      if (mode == BackupImportMode.replaceAll) {
        await _db.delete(_db.reminders).go();
        await _db.delete(_db.memoryPhotos).go();
        await _db.delete(_db.memoryTags).go();
        await _db.delete(_db.personTags).go();
        await _db.delete(_db.memoryParticipants).go();
        await _db.delete(_db.memories).go();
        await _db.delete(_db.people).go();
        await _db.delete(_db.tags).go();
      }

      for (final m in tagsList) {
        await _db.into(_db.tags).insert(
              TagsCompanion.insert(
                id: m['id'] as String,
                name: m['name'] as String,
                colorValue: m['colorValue'] as int,
                createdAt: DateTime.parse(m['createdAt'] as String),
              ),
              mode: insertMode,
            );
      }

      for (final m in peopleList) {
        await _db.into(_db.people).insert(
              PeopleCompanion.insert(
                id: m['id'] as String,
                name: m['name'] as String,
                details: Value(m['details'] as String?),
                birthdayMonth: Value(m['birthdayMonth'] as int?),
                birthdayDay: Value(m['birthdayDay'] as int?),
                birthdayYear: Value(m['birthdayYear'] as int?),
                photoPath: Value(m['photoPath'] as String?),
                isFavorite: Value((m['isFavorite'] as bool?) ?? false),
                createdAt: DateTime.parse(m['createdAt'] as String),
                updatedAt: DateTime.parse(m['updatedAt'] as String),
              ),
              mode: insertMode,
            );
      }

      for (final m in memoriesList) {
        await _db.into(_db.memories).insert(
              MemoriesCompanion.insert(
                id: m['id'] as String,
                note: m['note'] as String,
                happenedAt: DateTime.parse(m['happenedAt'] as String),
                memoryType: Value(m['memoryType'] as String?),
                locationName: Value(m['locationName'] as String?),
                latitude: Value((m['latitude'] as num?)?.toDouble()),
                longitude: Value((m['longitude'] as num?)?.toDouble()),
                createdAt: DateTime.parse(m['createdAt'] as String),
                updatedAt: DateTime.parse(m['updatedAt'] as String),
              ),
              mode: insertMode,
            );
      }

      for (final m in participantList) {
        await _db.into(_db.memoryParticipants).insert(
              MemoryParticipantsCompanion.insert(
                memoryId: m['memoryId'] as String,
                personId: m['personId'] as String,
              ),
              mode: insertMode,
            );
      }

      for (final m in personTagsList) {
        await _db.into(_db.personTags).insert(
              PersonTagsCompanion.insert(
                personId: m['personId'] as String,
                tagId: m['tagId'] as String,
              ),
              mode: insertMode,
            );
      }

      for (final m in memoryTagsList) {
        await _db.into(_db.memoryTags).insert(
              MemoryTagsCompanion.insert(
                memoryId: m['memoryId'] as String,
                tagId: m['tagId'] as String,
              ),
              mode: insertMode,
            );
      }

      for (final m in memoryPhotosList) {
        await _db.into(_db.memoryPhotos).insert(
              MemoryPhotosCompanion.insert(
                id: m['id'] as String,
                memoryId: m['memoryId'] as String,
                relativePath: m['relativePath'] as String,
                sortOrder: Value((m['sortOrder'] as int?) ?? 0),
                createdAt: DateTime.parse(m['createdAt'] as String),
              ),
              mode: insertMode,
            );
      }

      for (final m in remindersList) {
        await _db.into(_db.reminders).insert(
              RemindersCompanion.insert(
                id: m['id'] as String,
                title: m['title'] as String,
                notes: Value(m['notes'] as String?),
                remindAt: DateTime.parse(m['remindAt'] as String),
                kind: m['kind'] as String,
                isRecurringAnnual:
                    Value((m['isRecurringAnnual'] as bool?) ?? false),
                personId: Value(m['personId'] as String?),
                memoryId: Value(m['memoryId'] as String?),
                isDismissed: Value((m['isDismissed'] as bool?) ?? false),
                createdAt: DateTime.parse(m['createdAt'] as String),
                updatedAt: DateTime.parse(m['updatedAt'] as String),
              ),
              mode: insertMode,
            );
      }
    });

    // Re-schedule active local notifications after restore.
    final activeReminders = await (_db.select(_db.reminders)
          ..where((r) => r.isDismissed.equals(false)))
        .get();
    for (final r in activeReminders) {
      final local = r.remindAt.toLocal();
      if (r.isRecurringAnnual) {
        await _scheduler.scheduleAnnualBirthday(
          reminderId: r.id,
          title: r.title,
          body: r.notes ?? 'Remember to reach out or capture a memory.',
          month: local.month,
          day: local.day,
          payload: r.personId != null ? 'person:${r.personId}' : null,
        );
      } else if (local.isAfter(DateTime.now())) {
        await _scheduler.scheduleOneOff(
          reminderId: r.id,
          title: r.title,
          body: r.notes ?? 'Tap to open in Aletheia',
          when: local,
          payload: r.memoryId != null
              ? 'memory:${r.memoryId}'
              : (r.personId != null ? 'person:${r.personId}' : null),
        );
      }
    }

    return BackupImportResult(
      peopleImported: peopleList.length,
      memoriesImported: memoriesList.length,
      mediaRestored: mediaRestored,
      mediaMissing: mediaMissing,
    );
  }

  _ValidatedBackup _parseAndValidate(Uint8List zipBytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw const BackupFormatException(
        'Selected file is not a valid ZIP backup.',
      );
    }

    final filesByPath = <String, ArchiveFile>{
      for (final f in archive.files)
        if (f.isFile) p.posix.normalize(f.name): f,
    };

    final manifestFile = filesByPath['manifest.json'];
    final dataFile = filesByPath['data.json'];
    if (manifestFile == null || dataFile == null) {
      throw const BackupFormatException(
        'Backup is missing manifest.json or data.json.',
      );
    }

    final Map<String, dynamic> manifest;
    final Map<String, dynamic> data;
    final dataBytes = dataFile.content as List<int>;
    try {
      manifest =
          jsonDecode(utf8.decode(manifestFile.content as List<int>))
              as Map<String, dynamic>;
      data = jsonDecode(utf8.decode(dataBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupFormatException(
        'Backup contains corrupted JSON metadata.',
      );
    }

    final formatVersion = manifest['formatVersion'];
    if (formatVersion is! int ||
        formatVersion < 1 ||
        formatVersion > AppConfig.backupFormatVersion) {
      throw BackupFormatException(
        'Unsupported backup version: $formatVersion.',
      );
    }

    final expectedHash = manifest['dataSha256'] as String?;
    if (expectedHash != null && expectedHash.isNotEmpty) {
      final actualHash = sha256.convert(dataBytes).toString();
      if (actualHash != expectedHash) {
        throw const BackupFormatException(
          'Backup integrity check failed (data checksum mismatch).',
        );
      }
    }

    final peopleList = _listOfMaps(data, 'people');
    final memoriesList = _listOfMaps(data, 'memories');
    final tagsList = _listOfMaps(data, 'tags');
    final remindersList = _listOfMaps(data, 'reminders');
    final memoryPhotosList = _listOfMaps(data, 'memoryPhotos');

    final referencedMedia = <String>{
      for (final pItem in peopleList)
        if (pItem['photoPath'] is String &&
            (pItem['photoPath'] as String).isNotEmpty)
          pItem['photoPath'] as String,
      for (final photo in memoryPhotosList)
        if (photo['relativePath'] is String &&
            (photo['relativePath'] as String).isNotEmpty)
          photo['relativePath'] as String,
    };

    var foundMedia = 0;
    var missingMedia = 0;
    for (final relPath in referencedMedia) {
      if (filesByPath.containsKey(p.posix.normalize(relPath))) {
        foundMedia++;
      } else {
        missingMedia++;
      }
    }

    final exportedAtRaw = manifest['exportedAt'] as String?;
    final exportedAt =
        exportedAtRaw == null ? null : DateTime.tryParse(exportedAtRaw);

    return _ValidatedBackup(
      data: data,
      archiveFilesByPath: filesByPath,
      referencedMediaPaths: referencedMedia,
      preview: BackupPreview(
        formatVersion: formatVersion,
        exportedAt: exportedAt,
        peopleCount: peopleList.length,
        memoriesCount: memoriesList.length,
        tagsCount: tagsList.length,
        remindersCount: remindersList.length,
        mediaFoundCount: foundMedia,
        mediaMissingCount: missingMedia,
      ),
    );
  }

  static List<Map<String, dynamic>> _listOfMaps(
    Map<String, dynamic> data,
    String key,
  ) {
    final raw = data[key];
    if (raw == null) return const [];
    if (raw is! List) {
      throw BackupFormatException('Invalid "$key" section in backup.');
    }
    return raw.map((e) {
      if (e is! Map<String, dynamic>) {
        throw BackupFormatException('Invalid item in "$key" section.');
      }
      return e;
    }).toList();
  }
}

class _ValidatedBackup {
  const _ValidatedBackup({
    required this.data,
    required this.archiveFilesByPath,
    required this.referencedMediaPaths,
    required this.preview,
  });

  final Map<String, dynamic> data;
  final Map<String, ArchiveFile> archiveFilesByPath;
  final Set<String> referencedMediaPaths;
  final BackupPreview preview;
}
