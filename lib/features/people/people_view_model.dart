import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';

/// Filter state for the People directory.
class PeopleFilter {
  const PeopleFilter({
    this.query = '',
    this.tagId,
    this.favoritesOnly = false,
  });

  final String query;
  final String? tagId;
  final bool favoritesOnly;

  PeopleFilter copyWith({
    String? query,
    String? tagId,
    bool clearTag = false,
    bool? favoritesOnly,
  }) {
    return PeopleFilter(
      query: query ?? this.query,
      tagId: clearTag ? null : (tagId ?? this.tagId),
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    );
  }
}

class PeopleFilterNotifier extends Notifier<PeopleFilter> {
  @override
  PeopleFilter build() => const PeopleFilter();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void toggleFavoritesOnly() {
    state = state.copyWith(favoritesOnly: !state.favoritesOnly);
  }

  void selectTag(String? tagId) {
    if (state.tagId == tagId) {
      state = state.copyWith(clearTag: true);
    } else {
      state = state.copyWith(tagId: tagId);
    }
  }

  void clearAll() {
    state = const PeopleFilter();
  }
}

final peopleFilterProvider =
    NotifierProvider<PeopleFilterNotifier, PeopleFilter>(
  PeopleFilterNotifier.new,
);

/// Reactive stream of people matching the current [peopleFilterProvider].
final filteredPeopleProvider = StreamProvider<List<PersonWithTags>>((ref) {
  final filter = ref.watch(peopleFilterProvider);
  final repo = ref.watch(peopleRepositoryProvider);
  return repo.watchPeople(
    query: filter.query,
    tagId: filter.tagId,
    favoritesOnly: filter.favoritesOnly,
  );
});
