import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/people/people_view_model.dart';
import 'package:aletheia_dev/features/people/person_detail_page.dart';
import 'package:aletheia_dev/features/people/person_form_page.dart';
import 'package:aletheia_dev/features/people/widgets/tag_creator_dialog.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/tag_chip.dart';

/// Private, user-managed People directory with search, favorites, and tag
/// filtering. Never accesses system contacts.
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

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(peopleFilterProvider);
    final filterNotifier = ref.read(peopleFilterProvider.notifier);
    final tagsAsync = ref.watch(allTagsProvider);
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
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: const Text('Favorites'),
                    avatar: Icon(
                      filter.favoritesOnly ? Icons.star : Icons.star_border,
                      size: 16,
                      color: filter.favoritesOnly
                          ? AppColors.onPrimary
                          : AppColors.primary,
                    ),
                    selected: filter.favoritesOnly,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: filter.favoritesOnly
                          ? AppColors.onPrimary
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => filterNotifier.toggleFavoritesOnly(),
                  ),
                ),
                if (tagsAsync.hasValue)
                  for (final tag in tagsAsync.value!)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: Center(
                        child: TagChip(
                          label: tag.name,
                          colorValue: tag.colorValue,
                          selected: filter.tagId == tag.id,
                          onTap: () => filterNotifier.selectTag(tag.id),
                        ),
                      ),
                    ),
                Center(
                  child: ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('Tag'),
                    onPressed: () => showTagCreatorDialog(context, ref),
                  ),
                ),
              ],
            ),
          ),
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
                  final hasFilters = filter.query.isNotEmpty ||
                      filter.tagId != null ||
                      filter.favoritesOnly;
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

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  itemCount: people.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final item = people[index];
                    return _PersonCard(
                      item: item,
                      onTap: () => _openDetail(item.id),
                      onToggleFavorite: () => ref
                          .read(peopleRepositoryProvider)
                          .toggleFavorite(item.id, !item.isFavorite),
                    );
                  },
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
