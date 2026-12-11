import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:aletheia_dev/data/database/tables.dart';

part 'app_database.g.dart';

/// Local SQLite database for Aletheia using Drift.
@DriftDatabase(
  tables: [
    People,
    Memories,
    MemoryParticipants,
    Tags,
    PersonTags,
    MemoryTags,
    MemoryPhotos,
    Reminders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Future schema migrations will be handled incrementally here.
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'aletheia_archive');
  }
}
