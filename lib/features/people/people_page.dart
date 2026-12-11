import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/home/home_view_model.dart';
import 'package:aletheia_dev/features/people/people_view_model.dart';
import 'package:aletheia_dev/features/people/person_detail_page.dart';
import 'package:aletheia_dev/features/people/person_form_page.dart';
import 'package:aletheia_dev/features/people/widgets/tag_creator_dialog.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/tag_chip.dart';

/// Private, user-managed People directory with search, tag filtering,
/// favorites strip, and alphabetical A-Z grouping with counts.
class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage({super.key});

  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addPerson() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PersonFormPage()),
    );
  }

  void _openDetail(String personId) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PersonDetailPage(personId: personId),
      ),
    );
  }

  String _letterFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '#';
    final first = trimmed[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(first) ? first : '#';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filter = ref.watch(peopleFilterProvider);
    final filterNotifier = ref.read(peopleFilterProvider.notifier);
    final tagsAsync = ref.watch(allTagsProvider);
    final favorites = ref.watch(favoritePeopleProvider);
    final peopleAsync = ref.watch(filteredPeopleProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('People'),
        actions: [
          IconButton(
            tooltip: 'Add person',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: _addPerson,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: filterNotifier.setQuery,
              decoration: InputDecoration(
                hintText: 'Search people or details...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: filter.query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          filterNotifier.setQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (tagsAsync.hasValue)
                            for (final tag in tagsAsync.value!)
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.sm,
                                ),
                                child: TagChip(
                                  label: tag.name,
                                  colorValue: tag.colorValue,
                                  selected: filter.tagId == tag.id,
                                  onTap: () =>
                                      filterNotifier.selectTag(tag.id),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Tag'),
                    onPressed: () => showTagCreatorDialog(context, ref),
                  ),
                ],
              ),
            ),
          ),
          if (favorites.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Favorites',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                itemCount: favorites.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) {
                  final item = favorites[index];
                  return GestureDetector(
                    onTap: () => _openDetail(item.id),
                    child: SizedBox(
                      width: 64,
                      child: Column(
                        children: [
                          PersonAvatar(
                            name: item.name,
                            photoPath: item.person.photoPath,
                            radius: 26,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: peopleAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline,
                title: 'Could not load people',
                message: '$e',
              ),
              data: (people) {
                if (people.isEmpty) {
                  final hasFilters =
                      filter.query.isNotEmpty || filter.tagId != null;
                  return EmptyState(
                    icon: Icons.people_outline,
                    title: hasFilters ? 'No matching people' : 'No people yet',
                    message: hasFilters
                        ? 'Try clearing your search or tag filter.'
                        : 'Add the people you want to remember here.',
                    actionLabel: hasFilters ? 'Clear filters' : 'Add person',
                    onAction: hasFilters
                        ? () {
                            _searchController.clear();
                            filterNotifier.clearAll();
                          }
                        : _addPerson,
                  );
                }

                // Group sorted people by initial letter.
                final groups = <String, List<PersonWithTags>>{};
                for (final item in people) {
                  final letter = _letterFor(item.name);
                  groups.putIfAbsent(letter, () => []).add(item);
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        '${people.length} ${people.length == 1 ? 'person' : 'people'}',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.sm,
                          bottom: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Text(
                              entry.key,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${entry.value.length}',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final item in entry.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _PersonCard(
                            item: item,
                            onTap: () => _openDetail(item.id),
                            onToggleFavorite: () => ref
                                .read(peopleRepositoryProvider)
                                .toggleFavorite(item.id, !item.isFavorite),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.item,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final PersonWithTags item;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final person = item.person;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdAll,
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                PersonAvatar(
                  name: person.name,
                  photoPath: person.photoPath,
                  radius: 26,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (person.details != null &&
                          person.details!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          person.details!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (item.tags.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final tag in item.tags)
                              TagChip(
                                label: tag.name,
                                colorValue: tag.colorValue,
                                compact: true,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip:
                      person.isFavorite ? 'Remove favorite' : 'Mark favorite',
                  icon: Icon(
                    person.isFavorite ? Icons.star : Icons.star_border,
                    color: person.isFavorite
                        ? AppColors.primary
                        : AppColors.textHint,
                  ),
                  onPressed: onToggleFavorite,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
