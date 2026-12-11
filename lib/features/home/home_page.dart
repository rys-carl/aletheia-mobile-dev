import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/features/backup/backup_page.dart';
import 'package:aletheia_dev/features/home/home_view_model.dart';
import 'package:aletheia_dev/features/memories/memory_detail_page.dart';
import 'package:aletheia_dev/features/memories/memory_form_page.dart';
import 'package:aletheia_dev/features/people/person_detail_page.dart';
import 'package:aletheia_dev/features/reminders/reminder_form_sheet.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/memory_summary_card.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/section_card.dart';

/// Home tab: calm overview with time-of-day greeting, upcoming birthdays,
/// follow-up reminders, favorite people, and recent memories.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final birthdays = ref.watch(upcomingBirthdaysProvider);
    final favorites = ref.watch(favoritePeopleProvider);
    final remindersAsync = ref.watch(activeRemindersProvider);
    final memoriesAsync = ref.watch(allMemoriesProvider);

    final followUps = (remindersAsync.valueOrNull ?? const [])
        .where((r) => r.kind == 'follow_up')
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aletheia'),
        actions: [
          IconButton(
            tooltip: 'Add reminder',
            icon: const Icon(Icons.notifications_none),
            onPressed: () => showReminderFormSheet(context),
          ),
          IconButton(
            tooltip: 'Backup & Restore',
            icon: const Icon(Icons.archive_outlined),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(builder: (_) => const BackupPage()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          Text(
            timeOfDayGreeting(),
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Your memories, all in one place',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (birthdays.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            const _SectionTitle('Upcoming Birthdays'),
            const SizedBox(height: AppSpacing.sm),
            for (final b in birthdays)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => PersonDetailPage(personId: b.person.id),
                    ),
                  ),
                  child: SectionCard(
                    child: Row(
                      children: [
                        PersonAvatar(
                          name: b.person.name,
                          photoPath: b.person.photoPath,
                          radius: 20,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            b.person.name,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: AppRadius.smAll,
                          ),
                          child: Text(
                            b.isToday
                                ? 'Today'
                                : b.daysUntil == 1
                                    ? 'Tomorrow'
                                    : 'In ${b.daysUntil} days',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          if (followUps.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            const _SectionTitle('Follow-up Reminders'),
            const SizedBox(height: AppSpacing.sm),
            for (final reminder in followUps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap: reminder.memoryId != null
                      ? () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => MemoryDetailPage(
                                memoryId: reminder.memoryId!,
                              ),
                            ),
                          )
                      : () => showReminderFormSheet(context, existing: reminder),
                  child: SectionCard(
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
                                reminder.title,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatDisplayDateTime(
                                  reminder.remindAt.toLocal(),
                                ),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () => showReminderFormSheet(
                            context,
                            existing: reminder,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          icon: const Icon(
                            Icons.check_circle_outline,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () => ref
                              .read(remindersRepositoryProvider)
                              .dismissReminder(reminder.id),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          if (favorites.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            const _SectionTitle('Favorites'),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: favorites.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (context, index) {
                  final item = favorites[index];
                  return GestureDetector(
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => PersonDetailPage(personId: item.id),
                      ),
                    ),
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        children: [
                          PersonAvatar(
                            name: item.name,
                            photoPath: item.person.photoPath,
                            radius: 28,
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
          const SizedBox(height: AppSpacing.xl),
          const _SectionTitle('Recent Memories'),
          const SizedBox(height: AppSpacing.sm),
          memoriesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => EmptyState(
              icon: Icons.error_outline,
              title: 'Could not load memories',
              message: '$e',
            ),
            data: (memories) {
              if (memories.isEmpty) {
                return EmptyState(
                  icon: Icons.auto_stories_outlined,
                  title: 'No memories yet',
                  message:
                      'Tap + below to capture a note, moment, or experience.',
                  actionLabel: 'Capture memory',
                  onAction: () => Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const MemoryFormPage(),
                    ),
                  ),
                );
              }
              final recent = memories.take(10).toList();
              return Column(
                children: [
                  for (final detail in recent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: MemorySummaryCard(
                        detail: detail,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MemoryDetailPage(memoryId: detail.id),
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
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}
