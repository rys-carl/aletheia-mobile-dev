import 'package:drift/drift.dart';

import 'package:aletheia_dev/data/database/app_database.dart';

/// Repository managing birthday and follow-up reminders in local SQLite.
class RemindersRepository {
  RemindersRepository(this._db);

  final AppDatabase _db;

  /// Watches all non-dismissed reminders ordered by [remindAt] ascending.
  Stream<List<Reminder>> watchActiveReminders() {
    return (_db.select(_db.reminders)
          ..where((r) => r.isDismissed.equals(false))
          ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
        .watch();
  }

  Future<void> dismissReminder(String id) async {
    await (_db.update(_db.reminders)..where((r) => r.id.equals(id))).write(
      RemindersCompanion(
        isDismissed: const Value(true),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }
}
