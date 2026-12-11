import 'package:drift/drift.dart';

/// People the user chooses to record in their private archive.
class People extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get details => text().nullable()();
  IntColumn get birthdayMonth => integer().nullable()();
  IntColumn get birthdayDay => integer().nullable()();
  IntColumn get birthdayYear => integer().nullable()();
  TextColumn get photoPath => text().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Recorded life memories (note-first, with optional metadata and coordinates).
class Memories extends Table {
  TextColumn get id => text()();
  TextColumn get note => text()();
  DateTimeColumn get happenedAt => dateTime()();
  TextColumn get memoryType => text().nullable()();
  TextColumn get locationName => text().nullable()();
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Many-to-many join between memories and people.
class MemoryParticipants extends Table {
  TextColumn get memoryId =>
      text().references(Memories, #id, onDelete: KeyAction.cascade)();
  TextColumn get personId =>
      text().references(People, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {memoryId, personId};
}

/// User-created, color-tinted tags shared across People and Memories.
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get colorValue => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Many-to-many join between people and tags.
class PersonTags extends Table {
  TextColumn get personId =>
      text().references(People, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {personId, tagId};
}

/// Many-to-many join between memories and tags.
class MemoryTags extends Table {
  TextColumn get memoryId =>
      text().references(Memories, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {memoryId, tagId};
}

/// Local image attachments belonging to a memory.
class MemoryPhotos extends Table {
  TextColumn get id => text()();
  TextColumn get memoryId =>
      text().references(Memories, #id, onDelete: KeyAction.cascade)();
  TextColumn get relativePath => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Birthday and follow-up reminders stored locally.
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get remindAt => dateTime()();
  TextColumn get kind => text()(); // 'birthday' | 'follow_up'
  BoolColumn get isRecurringAnnual =>
      boolean().withDefault(const Constant(false))();
  TextColumn get personId => text()
      .nullable()
      .references(People, #id, onDelete: KeyAction.cascade)();
  TextColumn get memoryId => text()
      .nullable()
      .references(Memories, #id, onDelete: KeyAction.cascade)();
  BoolColumn get isDismissed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
