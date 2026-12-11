import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:aletheia_dev/data/database/app_database.dart';

/// Repository for user-created, color-tinted tags.
class TagsRepository {
  TagsRepository(this._db);

  final AppDatabase _db;
  final Uuid _uuid = const Uuid();

  /// Preset calm color palette for user-created tags.
  static const List<int> presetColors = [
    0xFF2B4D4D, // Forest sage (primary)
    0xFF3E6B6B, // Deep teal
    0xFF5A7D5A, // Moss green
    0xFF8C6D46, // Warm ochre
    0xFF9B5A4A, // Terracotta
    0xFF6B5B7B, // Muted plum
    0xFF4A668C, // Slate blue
    0xFF7A6A5D, // Warm taupe
  ];

  Stream<List<Tag>> watchAllTags() {
    return (_db.select(_db.tags)
          ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]))
        .watch();
  }

  Future<Tag> createTag({
    required String name,
    required int colorValue,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tag name cannot be empty.');
    }
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    final companion = TagsCompanion.insert(
      id: id,
      name: trimmed,
      colorValue: colorValue,
      createdAt: now,
    );
    await _db.into(_db.tags).insert(companion);
    return Tag(id: id, name: trimmed, colorValue: colorValue, createdAt: now);
  }

  Future<void> deleteTag(String tagId) async {
    await (_db.delete(_db.tags)..where((t) => t.id.equals(tagId))).go();
  }
}
