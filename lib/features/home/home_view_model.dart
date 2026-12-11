import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';

/// A person paired with how many days remain until their next birthday.
class UpcomingBirthday {
  const UpcomingBirthday({
    required this.person,
    required this.daysUntil,
  });

  final PeopleData person;
  final int daysUntil;

  bool get isToday => daysUntil == 0;
}

/// Computes upcoming birthdays within [withinDays] from [now].
List<UpcomingBirthday> computeUpcomingBirthdays(
  List<PersonWithTags> people, {
  DateTime? now,
  int withinDays = 30,
}) {
  final today = now ?? DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final results = <UpcomingBirthday>[];

  for (final item in people) {
    final p = item.person;
    final month = p.birthdayMonth;
    final day = p.birthdayDay;
    if (month == null || day == null) continue;

    var next = DateTime(todayDate.year, month, day);
    if (next.isBefore(todayDate)) {
      next = DateTime(todayDate.year + 1, month, day);
    }
    final days = next.difference(todayDate).inDays;
    if (days <= withinDays) {
      results.add(UpcomingBirthday(person: p, daysUntil: days));
    }
  }

  results.sort((a, b) => a.daysUntil.compareTo(b.daysUntil));
  return results;
}

/// Returns a calm time-of-day greeting.
String timeOfDayGreeting([DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  if (hour < 12) return 'Good morning!';
  if (hour < 17) return 'Good afternoon!';
  return 'Good evening';
}

final upcomingBirthdaysProvider = Provider<List<UpcomingBirthday>>((ref) {
  final people = ref.watch(allPeopleProvider).valueOrNull ?? const [];
  return computeUpcomingBirthdays(people);
});

final favoritePeopleProvider = Provider<List<PersonWithTags>>((ref) {
  final people = ref.watch(allPeopleProvider).valueOrNull ?? const [];
  return people.where((p) => p.isFavorite).toList();
});
