import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/memories/memory_detail_page.dart';
import 'package:aletheia_dev/features/memories/memory_form_page.dart';
import 'package:aletheia_dev/features/people/person_form_page.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/confirm_dialog.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/section_card.dart';
import 'package:aletheia_dev/widgets/tag_chip.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Detail view for a person: profile details, tags, birthday, and associated
/// memories.
class PersonDetailPage extends ConsumerWidget {
  const PersonDetailPage({super.key, required this.personId});

  final String personId;

  String? _formatBirthday(PersonWithTags item) {
    final m = item.person.birthdayMonth;
    final d = item.person.birthdayDay;
    if (m == null || d == null) return null;
    final y = item.person.birthdayYear;
    final base = '$d ${_monthNames[m - 1]}';
    return y == null ? base : '$base $y';
  }

  Future<void> _deletePerson(
    BuildContext context,
    WidgetRef ref,
    PersonWithTags item,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${item.name}?',
      message:
          'This removes ${item.name} from your People directory. Existing memories will remain in your archive.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(peopleRepositoryProvider).deletePerson(item.id);
    if (!context.mounted) return;
    showAppSnackBar(context, '${item.name} deleted.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final personAsync = ref.watch(personByIdProvider(personId));
    final memoriesAsync = ref.watch(personMemoriesProvider(personId));
    final textTheme = Theme.of(context).textTheme;

    return personAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load person',
          message: '$e',
        ),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Person not found',
              message: 'This record may have been deleted.',
            ),
          );
        }

        final person = item.person;
        final birthday = _formatBirthday(item);

        return Scaffold(
          appBar: AppBar(
            title: Text(person.name),
            actions: [
              IconButton(
                tooltip:
                    person.isFavorite ? 'Remove favorite' : 'Mark favorite',
                icon: Icon(
                  person.isFavorite ? Icons.star : Icons.star_border,
                  color: person.isFavorite
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                onPressed: () => ref
                    .read(peopleRepositoryProvider)
                    .toggleFavorite(person.id, !person.isFavorite),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => PersonFormPage(existing: item),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _deletePerson(context, ref, item),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              SectionCard(
                child: Column(
                  children: [
                    PersonAvatar(
                      name: person.name,
                      photoPath: person.photoPath,
                      radius: 42,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      person.name,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (birthday != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cake_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            birthday,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (person.details != null &&
                        person.details!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        person.details!,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                    ],
                    if (item.tags.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final tag in item.tags)
                            TagChip(
                              label: tag.name,
                              colorValue: tag.colorValue,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Memories',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => MemoryFormPage(initialPerson: person),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add memory'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              memoriesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Text('Could not load memories: $e'),
                data: (memories) {
                  if (memories.isEmpty) {
                    return const SectionCard(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: Text(
                          'No memories recorded with this person yet.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final mem in memories)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: InkWell(
                            borderRadius: AppRadius.mdAll,
                            onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    MemoryDetailPage(memoryId: mem.id),
                              ),
                            ),
                            child: SectionCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatDisplayDateTime(
                                      mem.happenedAt.toLocal(),
                                    ),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    mem.note,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
