import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/data/repositories/memories_repository.dart';
import 'package:aletheia_dev/domain/models/memory_detail.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/people/widgets/tag_creator_dialog.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/form_section.dart';
import 'package:aletheia_dev/widgets/local_photo.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/photo_source_sheet.dart';
import 'package:aletheia_dev/widgets/picker_field.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';
import 'package:aletheia_dev/widgets/tag_chip.dart';

/// Note-first quick capture and memory editor.
class MemoryFormPage extends ConsumerStatefulWidget {
  const MemoryFormPage({
    super.key,
    this.existing,
    this.initialPerson,
  });

  final MemoryDetail? existing;
  final PeopleData? initialPerson;

  @override
  ConsumerState<MemoryFormPage> createState() => _MemoryFormPageState();
}

class _MemoryFormPageState extends ConsumerState<MemoryFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _noteController;
  late final TextEditingController _locationController;
  late final TextEditingController _participantQueryController;
  late final TextEditingController _reminderTitleController;

  late DateTime _happenedAt;
  String? _memoryType;
  double? _latitude;
  double? _longitude;
  bool _locating = false;

  final List<PeopleData> _selectedParticipants = [];
  late Set<String> _selectedTagIds;
  final List<XFile> _pendingPhotos = [];
  final Set<String> _removedPhotoIds = {};

  bool _hasReminder = false;
  DateTime? _remindAt;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _noteController = TextEditingController(text: existing?.note ?? '');
    _locationController = TextEditingController(
      text: existing?.memory.locationName ?? '',
    );
    _participantQueryController = TextEditingController();

    _happenedAt = existing?.happenedAt.toLocal() ?? DateTime.now();
    _memoryType = existing?.memory.memoryType;
    _latitude = existing?.memory.latitude;
    _longitude = existing?.memory.longitude;

    if (existing != null) {
      _selectedParticipants.addAll(existing.participants);
    } else if (widget.initialPerson != null) {
      _selectedParticipants.add(widget.initialPerson!);
    }

    _selectedTagIds = {
      for (final t in existing?.tags ?? const []) t.id,
    };

    final existingFollowUp = existing?.reminders
        .where((r) => r.kind == 'follow_up')
        .firstOrNull;
    _hasReminder = existingFollowUp != null;
    _remindAt = existingFollowUp?.remindAt.toLocal();
    _reminderTitleController = TextEditingController(
      text: existingFollowUp?.title ?? '',
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    _locationController.dispose();
    _participantQueryController.dispose();
    _reminderTitleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _happenedAt,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _happenedAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _happenedAt.hour,
        _happenedAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_happenedAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _happenedAt = DateTime(
        _happenedAt.year,
        _happenedAt.month,
        _happenedAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _captureCoordinates() async {
    setState(() => _locating = true);
    final result =
        await ref.read(locationServiceProvider).getCurrentCoordinates();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result.hasCoordinates) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    } else if (result.message != null) {
      showAppSnackBar(context, result.message!);
    }
  }

  Future<void> _createInlinePerson(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty) return;
    final id = await ref.read(peopleRepositoryProvider).createPerson(name: name);
    final created = await ref.read(peopleRepositoryProvider).watchPersonById(id).first;
    if (!mounted || created == null) return;
    setState(() {
      if (!_selectedParticipants.any((p) => p.id == created.id)) {
        _selectedParticipants.add(created.person);
      }
      _participantQueryController.clear();
    });
  }

  Future<void> _pickPhotos() async {
    final files = await pickPhotos(context);
    if (files.isEmpty || !mounted) return;
    setState(() => _pendingPhotos.addAll(files));
  }

  Future<void> _pickReminderDateTime() async {
    final now = DateTime.now();
    final base = _remindAt ?? now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (!mounted) return;
    final effectiveTime = time ?? TimeOfDay.fromDateTime(base);
    setState(() {
      _remindAt = DateTime(
        date.year,
        date.month,
        date.day,
        effectiveTime.hour,
        effectiveTime.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_hasReminder && _remindAt == null) {
      showAppSnackBar(context, 'Choose a date and time for the reminder.');
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(memoriesRepositoryProvider);
      final participantIds = _selectedParticipants.map((p) => p.id).toList();
      final tagIds = _selectedTagIds.toList();
      final newPhotoPaths = _pendingPhotos.map((x) => x.path).toList();

      if (_isEditing) {
        await repo.updateMemory(
          id: widget.existing!.id,
          note: _noteController.text,
          happenedAt: _happenedAt,
          memoryType: _memoryType,
          locationName: _locationController.text,
          latitude: _latitude,
          longitude: _longitude,
          participantIds: participantIds,
          tagIds: tagIds,
          newSourcePhotoPaths: newPhotoPaths,
          removedPhotoIds: _removedPhotoIds.toList(),
          followUpRemindAt: _hasReminder ? _remindAt : null,
          followUpTitle: _reminderTitleController.text,
          clearFollowUp: !_hasReminder,
        );
      } else {
        await repo.createMemory(
          note: _noteController.text,
          happenedAt: _happenedAt,
          memoryType: _memoryType,
          locationName: _locationController.text,
          latitude: _latitude,
          longitude: _longitude,
          participantIds: participantIds,
          tagIds: tagIds,
          sourcePhotoPaths: newPhotoPaths,
          followUpRemindAt: _hasReminder ? _remindAt : null,
          followUpTitle: _reminderTitleController.text,
        );
      }

      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Memory updated.' : 'Memory saved.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Could not save memory: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final allPeopleAsync = ref.watch(allPeopleProvider);
    final tagsAsync = ref.watch(allTagsProvider);
    final query = _participantQueryController.text.trim().toLowerCase();

    final availablePeople = allPeopleAsync.valueOrNull ?? const <PersonWithTags>[];
    final suggestions = query.isEmpty
        ? const <PersonWithTags>[]
        : availablePeople.where((item) {
            final alreadySelected =
                _selectedParticipants.any((p) => p.id == item.id);
            return !alreadySelected &&
                item.name.toLowerCase().contains(query);
          }).toList();

    final exactMatchExists = availablePeople.any(
      (item) => item.name.trim().toLowerCase() == query,
    );

    final existingPhotos = (widget.existing?.photos ?? const <MemoryPhoto>[])
        .where((p) => !_removedPhotoIds.contains(p.id))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Memory' : 'Capture Memory'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextFormField(
              controller: _noteController,
              autofocus: !_isEditing,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'What would you like to remember?',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Write a short note to save this memory.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: PickerField(
                    icon: Icons.calendar_today_outlined,
                    text: formatDisplayDate(_happenedAt),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PickerField(
                    icon: Icons.schedule_outlined,
                    text: formatDisplayTime(_happenedAt),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            FormSection(
              label: 'People (optional)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_selectedParticipants.isNotEmpty) ...[
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final person in _selectedParticipants)
                          InputChip(
                            avatar: PersonAvatar(
                              name: person.name,
                              photoPath: person.photoPath,
                              radius: 12,
                            ),
                            label: Text(person.name),
                            onDeleted: () => setState(() {
                              _selectedParticipants
                                  .removeWhere((p) => p.id == person.id);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextField(
                    controller: _participantQueryController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Type a name to add or create...',
                      prefixIcon: Icon(Icons.person_search_outlined),
                    ),
                  ),
                  if (query.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final item in suggestions.take(5))
                            ListTile(
                              dense: true,
                              leading: PersonAvatar(
                                name: item.name,
                                photoPath: item.person.photoPath,
                                radius: 16,
                              ),
                              title: Text(item.name),
                              onTap: () => setState(() {
                                _selectedParticipants.add(item.person);
                                _participantQueryController.clear();
                              }),
                            ),
                          if (!exactMatchExists)
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.person_add_alt_1_outlined,
                                color: AppColors.primary,
                              ),
                              title: Text(
                                'Create "${_participantQueryController.text.trim()}"',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onTap: () => _createInlinePerson(
                                _participantQueryController.text,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Type (optional)',
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final type in MemoriesRepository.defaultMemoryTypes)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(type),
                          selected: _memoryType == type,
                          onSelected: (selected) => setState(
                            () => _memoryType = selected ? type : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Location (optional)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _locationController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: 'Place or city',
                      prefixIcon: const Icon(Icons.place_outlined),
                      suffixIcon: _locating
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(
                              tooltip: 'Save current GPS coordinates',
                              icon: Icon(
                                _latitude != null
                                    ? Icons.gps_fixed
                                    : Icons.gps_not_fixed,
                                color: _latitude != null
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              onPressed: _captureCoordinates,
                            ),
                    ),
                  ),
                  if (_latitude != null && _longitude != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text(
                          'GPS: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        GestureDetector(
                          onTap: () => setState(() {
                            _latitude = null;
                            _longitude = null;
                          }),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Tags (optional)',
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (tagsAsync.hasValue)
                    for (final tag in tagsAsync.value!)
                      TagChip(
                        label: tag.name,
                        colorValue: tag.colorValue,
                        selected: _selectedTagIds.contains(tag.id),
                        onTap: () => setState(() {
                          if (_selectedTagIds.contains(tag.id)) {
                            _selectedTagIds.remove(tag.id);
                          } else {
                            _selectedTagIds.add(tag.id);
                          }
                        }),
                      ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('New tag'),
                    onPressed: () async {
                      final tag = await showTagCreatorDialog(context, ref);
                      if (tag != null && mounted) {
                        setState(() => _selectedTagIds.add(tag.id));
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Photos (optional)',
              child: SizedBox(
                height: 96,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _AddPhotoTile(onTap: _pickPhotos),
                    for (final photo in existingPhotos)
                      _PhotoTile(
                        onRemove: () =>
                            setState(() => _removedPhotoIds.add(photo.id)),
                        child: FutureBuilder<String>(
                          future: ref
                              .read(localMediaServiceProvider)
                              .resolvePath(photo.relativePath),
                          builder: (context, snap) => snap.data == null
                              ? const ColoredBox(color: AppColors.surfaceMuted)
                              : LocalPhoto(path: snap.data!, cacheWidth: 250),
                        ),
                      ),
                    for (var i = 0; i < _pendingPhotos.length; i++)
                      _PhotoTile(
                        onRemove: () =>
                            setState(() => _pendingPhotos.removeAt(i)),
                        child: Image.file(
                          File(_pendingPhotos[i].path),
                          fit: BoxFit.cover,
                          cacheWidth: 250,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Follow-up reminder'),
              subtitle: const Text('Optional reminder to revisit this memory'),
              value: _hasReminder,
              onChanged: (v) {
                setState(() {
                  _hasReminder = v;
                  if (v && _remindAt == null) {
                    _remindAt = DateTime.now().add(const Duration(days: 1));
                  }
                });
              },
            ),
            if (_hasReminder) ...[
              PickerField(
                icon: Icons.notifications_active_outlined,
                text: _remindAt == null
                    ? null
                    : formatDisplayDateTime(_remindAt!),
                placeholder: 'Select reminder date & time',
                onTap: _pickReminderDateTime,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _reminderTitleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Reminder note (optional)',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: _isEditing ? 'Save Changes' : 'Save Memory',
              loading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_photo_alternate_outlined, color: AppColors.primary),
              SizedBox(height: 4),
              Text(
                'Add',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.child, required this.onRemove});

  final Widget child;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: SizedBox(width: 96, height: 96, child: child),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
