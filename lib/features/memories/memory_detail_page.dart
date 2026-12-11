import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/memory_detail.dart';
import 'package:aletheia_dev/features/memories/memory_form_page.dart';
import 'package:aletheia_dev/features/people/person_detail_page.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/confirm_dialog.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/local_photo.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/photo_viewer.dart';
import 'package:aletheia_dev/widgets/section_card.dart';
import 'package:aletheia_dev/widgets/tag_chip.dart';

/// Detail view for a single memory: note, date/time, participants, tags,
/// location, local photos, and follow-up reminders.
class MemoryDetailPage extends ConsumerWidget {
  const MemoryDetailPage({super.key, required this.memoryId});

  final String memoryId;

  Future<void> _deleteMemory(
    BuildContext context,
    WidgetRef ref,
    MemoryDetail item,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete memory?',
      message: 'This permanently removes this memory and its attached photos.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(memoriesRepositoryProvider).deleteMemory(item.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Memory deleted.');
    Navigator.of(context).pop();
  }

  Future<void> _openViewer(
    BuildContext context,
    WidgetRef ref,
    MemoryDetail item,
    int initialIndex,
  ) async {
    final media = ref.read(localMediaServiceProvider);
    final resolvedPaths = <String>[];
    for (final p in item.photos) {
      resolvedPaths.add(await media.resolvePath(p.relativePath));
    }
    if (!context.mounted) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewer(
          paths: resolvedPaths,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memoryAsync = ref.watch(memoryByIdProvider(memoryId));
    final textTheme = Theme.of(context).textTheme;

    return memoryAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load memory',
          message: '$e',
        ),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.auto_stories_outlined,
              title: 'Memory not found',
              message: 'This memory may have been deleted.',
            ),
          );
        }

        final m = item.memory;
        final hasLocation =
            (m.locationName != null && m.locationName!.isNotEmpty) ||
                (m.latitude != null && m.longitude != null);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Memory'),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => MemoryFormPage(existing: item),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _deleteMemory(context, ref, item),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatDisplayDateTime(m.happenedAt.toLocal()),
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (m.memoryType != null && m.memoryType!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 3,
                            ),
                            decoration: const BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: AppRadius.smAll,
                            ),
                            child: Text(
                              m.memoryType!,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      m.note,
                      style: textTheme.bodyLarge?.copyWith(height: 1.5),
                    ),
                    if (hasLocation) ...[
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              m.locationName ??
                                  '${m.latitude!.toStringAsFixed(4)}, ${m.longitude!.toStringAsFixed(4)}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (item.photos.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  height: 160,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: item.photos.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final photo = item.photos[index];
                      return GestureDetector(
                        onTap: () => _openViewer(context, ref, item, index),
                        child: ClipRRect(
                          borderRadius: AppRadius.mdAll,
                          child: SizedBox(
                            width: 160,
                            height: 160,
                            child: FutureBuilder<String>(
                              future: ref
                                  .read(localMediaServiceProvider)
                                  .resolvePath(photo.relativePath),
                              builder: (context, snap) => snap.data == null
                                  ? const ColoredBox(
                                      color: AppColors.surfaceMuted,
                                    )
                                  : LocalPhoto(
                                      path: snap.data!,
                                      cacheWidth: 400,
                                    ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              if (item.participants.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'People',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final person in item.participants)
                      ActionChip(
                        avatar: PersonAvatar(
                          name: person.name,
                          photoPath: person.photoPath,
                          radius: 12,
                        ),
                        label: Text(person.name),
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PersonDetailPage(personId: person.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (item.tags.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Tags',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final tag in item.tags)
                      TagChip(
                        label: tag.name,
                        colorValue: tag.colorValue,
                      ),
                  ],
                ),
              ],
              if (item.reminders.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                for (final r in item.reminders)
                  SectionCard(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatDisplayDateTime(r.remindAt.toLocal()),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
