import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/data/database/app_database.dart';

/// Singleton [AppDatabase] provider. Overridden in tests with an in-memory DB.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
