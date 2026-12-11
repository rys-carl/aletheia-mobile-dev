import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/picker_field.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';

/// Opens a bottom sheet to create or edit a local reminder.
Future<void> showReminderFormSheet(
  BuildContext context, {
  Reminder? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReminderFormSheet(existing: existing),
  );
}

class _ReminderFormSheet extends ConsumerStatefulWidget {
  const _ReminderFormSheet({this.existing});

  final Reminder? existing;

  @override
  ConsumerState<_ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends ConsumerState<_ReminderFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late DateTime _remindAt;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existing?.title ?? '');
    _notesController = TextEditingController(text: widget.existing?.notes ?? '');
    _remindAt = widget.existing?.remindAt.toLocal() ??
        DateTime.now().add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _remindAt.isBefore(now) ? now : _remindAt,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_remindAt),
    );
    if (!mounted) return;
    final effective = time ?? TimeOfDay.fromDateTime(_remindAt);
    setState(() {
      _remindAt = DateTime(
        date.year,
        date.month,
        date.day,
        effective.hour,
        effective.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(remindersRepositoryProvider);
      if (_isEditing) {
        await repo.updateReminder(
          id: widget.existing!.id,
          title: _titleController.text,
          notes: _notesController.text,
          remindAt: _remindAt,
        );
      } else {
        await repo.createFollowUpReminder(
          title: _titleController.text,
          notes: _notesController.text,
          remindAt: _remindAt,
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Reminder updated.' : 'Reminder scheduled.',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Could not save reminder: $e');
    }
  }

  Future<void> _delete() async {
    if (!_isEditing) return;
    await ref.read(remindersRepositoryProvider).deleteReminder(widget.existing!.id);
    if (!mounted) return;
    showAppSnackBar(context, 'Reminder deleted.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit Reminder' : 'New Reminder',
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_isEditing)
                    IconButton(
                      tooltip: 'Delete reminder',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.danger,
                      ),
                      onPressed: _saving ? null : _delete,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _titleController,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'What do you want to remember to do?',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a title.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _notesController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Notes (optional)',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PickerField(
                icon: Icons.notifications_active_outlined,
                text: formatDisplayDateTime(_remindAt),
                onTap: _pickDateTime,
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: _isEditing ? 'Save Changes' : 'Schedule Reminder',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
