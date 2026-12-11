import 'package:aletheia_dev/data/database/app_database.dart';

/// A memory record bundled with its participants, tags, local photos, and
/// linked reminders.
class MemoryDetail {
  const MemoryDetail({
    required this.memory,
    required this.participants,
    required this.tags,
    required this.photos,
    required this.reminders,
  });

  final Memory memory;
  final List<PeopleData> participants;
  final List<Tag> tags;
  final List<MemoryPhoto> photos;
  final List<Reminder> reminders;

  String get id => memory.id;
  String get note => memory.note;
  DateTime get happenedAt => memory.happenedAt;
}
