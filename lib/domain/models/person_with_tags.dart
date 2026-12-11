import 'package:aletheia_dev/data/database/app_database.dart';

/// A person record bundled with their user-assigned color-tinted tags.
class PersonWithTags {
  const PersonWithTags({
    required this.person,
    required this.tags,
  });

  final PeopleData person;
  final List<Tag> tags;

  String get id => person.id;
  String get name => person.name;
  bool get isFavorite => person.isFavorite;
}
