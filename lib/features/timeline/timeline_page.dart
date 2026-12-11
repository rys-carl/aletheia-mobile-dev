import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/memory_detail.dart';
import 'package:aletheia_dev/features/memories/memory_detail_page.dart';
import 'package:aletheia_dev/widgets/empty_state.dart';
import 'package:aletheia_dev/widgets/memory_summary_card.dart';
import 'package:aletheia_dev/widgets/section_card.dart';

/// Chronological Timeline with an interactive week strip, date navigation,
/// upcoming reminders, and month-grouped memories.
class TimelinePage extends ConsumerStatefulWidget {
  const TimelinePage({super.key});

  @override
  ConsumerState<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends ConsumerState<TimelinePage> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _jumpToDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay ?? _focusedDay,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _focusedDay = picked;
      _selectedDay = picked;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final memoriesAsync = ref.watch(allMemoriesProvider);
    final remindersAsync = ref.watch(activeRemindersProvider);

    final allMemories = memoriesAsync.valueOrNull ?? const <MemoryDetail>[];
    final byDay = <String, List<MemoryDetail>>{};
    for (final item in allMemories) {
      final local = item.happenedAt.toLocal();
      byDay.putIfAbsent(_dayKey(local), () => []).add(item);
    }

    final visibleMemories = _selectedDay == null
        ? allMemories
        : (byDay[_dayKey(_selectedDay!)] ?? const <MemoryDetail>[]);

    final upcomingReminders = (remindersAsync.valueOrNull ?? const [])
        .where((r) => !r.remindAt.toLocal().isBefore(DateTime.now()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timeline'),
        actions: [
          IconButton(
            tooltip: 'Jump to date',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: _jumpToDate,
          ),
          TextButton(
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _focusedDay = now;
                _selectedDay = null;
              });
            },
            child: const Text('Today'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: TableCalendar<MemoryDetail>(
              firstDay: DateTime(1900),
              lastDay: DateTime(2100),
              focusedDay: _focusedDay,
              calendarFormat: CalendarFormat.week,
              startingDayOfWeek: StartingDayOfWeek.monday,
              availableCalendarFormats: const {
                CalendarFormat.week: 'Week',
              },
              selectedDayPredicate: (day) =>
                  _selectedDay != null && isSameDay(_selectedDay, day),
              eventLoader: (day) => byDay[_dayKey(day)] ?? const [],
              onDaySelected: (selected, focused) {
                setState(() {
                  _focusedDay = focused;
                  if (_selectedDay != null &&
                      isSameDay(_selectedDay, selected)) {
                    _selectedDay = null;
                  } else {
                    _selectedDay = selected;
                  }
                });
              },
              onPageChanged: (focused) => setState(() => _focusedDay = focused),
              calendarStyle: const CalendarStyle(
                todayDecoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                todayTextStyle: TextStyle(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
                ),
                selectedDecoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                markerDecoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                markersMaxCount: 3,
              ),
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
              ),
            ),
          ),
          if (_selectedDay != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              child: Row(
                children: [
                  Text(
                    formatDisplayDate(_selectedDay!),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _selectedDay = null),
                    child: const Text('Show all dates'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: memoriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(
                icon: Icons.error_outline,
                title: 'Could not load timeline',
                message: '$e',
              ),
              data: (_) {
                if (visibleMemories.isEmpty && upcomingReminders.isEmpty) {
                  return EmptyState(
                    icon: Icons.timeline_outlined,
                    title: _selectedDay == null
                        ? 'No memories yet'
                        : 'No memories on ${formatDisplayDate(_selectedDay!)}',
                    message: _selectedDay == null
                        ? 'Your chronological memories will appear here.'
                        : 'Tap "Show all dates" or pick another day.',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.xxl,
                  ),
                  children: [
                    if (_selectedDay == null &&
                        upcomingReminders.isNotEmpty) ...[
                      Text(
                        'Upcoming Reminders',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final r in upcomingReminders.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: SectionCard(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.notifications_none,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    r.title,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatDisplayDate(r.remindAt.toLocal()),
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    ..._buildMonthGroupedMemories(
                      context,
                      visibleMemories,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMonthGroupedMemories(
    BuildContext context,
    List<MemoryDetail> memories,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final widgets = <Widget>[];
    String? currentHeader;

    for (final detail in memories) {
      final header = formatMonthYear(detail.happenedAt.toLocal());
      if (header != currentHeader) {
        currentHeader = header;
        if (widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: AppSpacing.md));
        }
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              header,
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: MemorySummaryCard(
            detail: detail,
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => MemoryDetailPage(memoryId: detail.id),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }
}
