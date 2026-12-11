import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/domain/models/person_with_tags.dart';
import 'package:aletheia_dev/features/people/widgets/tag_creator_dialog.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/form_section.dart';
import 'package:aletheia_dev/widgets/person_avatar.dart';
import 'package:aletheia_dev/widgets/photo_source_sheet.dart';
import 'package:aletheia_dev/widgets/picker_field.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';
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

/// Create or edit a person in the user's private directory.
class PersonFormPage extends ConsumerStatefulWidget {
  const PersonFormPage({super.key, this.existing});

  final PersonWithTags? existing;

  @override
  ConsumerState<PersonFormPage> createState() => _PersonFormPageState();
}

class _PersonFormPageState extends ConsumerState<PersonFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _detailsController;

  int? _birthdayMonth;
  int? _birthdayDay;
  int? _birthdayYear;
  bool _includeBirthYear = true;
  bool _isFavorite = false;
  late Set<String> _selectedTagIds;

  String? _newPhotoPath;
  bool _removeExistingPhoto = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing?.person;
    _nameController = TextEditingController(text: p?.name ?? '');
    _detailsController = TextEditingController(text: p?.details ?? '');
    _birthdayMonth = p?.birthdayMonth;
    _birthdayDay = p?.birthdayDay;
    _birthdayYear = p?.birthdayYear;
    _includeBirthYear = p?.birthdayYear != null || p?.birthdayMonth == null;
    _isFavorite = p?.isFavorite ?? false;
    _selectedTagIds = {
      for (final t in widget.existing?.tags ?? const []) t.id,
    };
  }

  @override
  void dispose() {
    _nameController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await pickSinglePhoto(context);
    if (file == null || !mounted) return;
    setState(() {
      _newPhotoPath = file.path;
      _removeExistingPhoto = false;
    });
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final initial = (_birthdayMonth != null && _birthdayDay != null)
        ? DateTime(_birthdayYear ?? now.year, _birthdayMonth!, _birthdayDay!)
        : DateTime(now.year - 25, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _birthdayMonth = picked.month;
      _birthdayDay = picked.day;
      _birthdayYear = picked.year;
    });
  }

  String _birthdayLabel() {
    if (_birthdayMonth == null || _birthdayDay == null) {
      return 'Add birthday (optional)';
    }
    final base = '$_birthdayDay ${_monthNames[_birthdayMonth! - 1]}';
    if (_includeBirthYear && _birthdayYear != null) {
      return '$base $_birthdayYear';
    }
    return base;
  }

  Future<void> _createNewTag() async {
    final tag = await showTagCreatorDialog(context, ref);
    if (tag != null && mounted) {
      setState(() => _selectedTagIds.add(tag.id));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final repo = ref.read(peopleRepositoryProvider);
      final yearToSave = _includeBirthYear ? _birthdayYear : null;

      if (_isEditing) {
        await repo.updatePerson(
          id: widget.existing!.id,
          name: _nameController.text,
          details: _detailsController.text,
          birthdayMonth: _birthdayMonth,
          birthdayDay: _birthdayDay,
          birthdayYear: yearToSave,
          newSourcePhotoPath: _newPhotoPath,
          removePhoto: _removeExistingPhoto,
          isFavorite: _isFavorite,
          tagIds: _selectedTagIds.toList(),
        );
      } else {
        await repo.createPerson(
          name: _nameController.text,
          details: _detailsController.text,
          birthdayMonth: _birthdayMonth,
          birthdayDay: _birthdayDay,
          birthdayYear: yearToSave,
          sourcePhotoPath: _newPhotoPath,
          isFavorite: _isFavorite,
          tagIds: _selectedTagIds.toList(),
        );
      }

      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Person updated.' : 'Person added.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Could not save person: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tagsAsync = ref.watch(allTagsProvider);
    final hasExistingPhoto =
        !_removeExistingPhoto && widget.existing?.person.photoPath != null;
    final hasAnyPhoto = _newPhotoPath != null || hasExistingPhoto;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Person' : 'Add Person'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        if (_newPhotoPath != null)
                          CircleAvatar(
                            radius: 44,
                            backgroundImage: FileImage(File(_newPhotoPath!)),
                          )
                        else
                          PersonAvatar(
                            name: _nameController.text.isEmpty
                                ? '?'
                                : _nameController.text,
                            photoPath: _removeExistingPhoto
                                ? null
                                : widget.existing?.person.photoPath,
                            radius: 44,
                          ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasAnyPhoto)
                    TextButton(
                      onPressed: () => setState(() {
                        _newPhotoPath = null;
                        _removeExistingPhoto = true;
                      }),
                      child: const Text('Remove photo'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Name',
              child: TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(hintText: 'Full name or nickname'),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a name.';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Details (optional)',
              child: TextFormField(
                controller: _detailsController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'How you know them, interests, or notes...',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Birthday (optional)',
              child: Column(
                children: [
                  PickerField(
                    icon: Icons.cake_outlined,
                    text: _birthdayMonth == null ? null : _birthdayLabel(),
                    placeholder: 'Add birthday (optional)',
                    onTap: _pickBirthday,
                    onClear: _birthdayMonth == null
                        ? null
                        : () => setState(() {
                              _birthdayMonth = null;
                              _birthdayDay = null;
                              _birthdayYear = null;
                            }),
                  ),
                  if (_birthdayMonth != null)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include birth year'),
                      value: _includeBirthYear,
                      onChanged: (v) =>
                          setState(() => _includeBirthYear = v ?? true),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Favorite'),
              subtitle: const Text('Keep this person easy to reach on Home'),
              value: _isFavorite,
              onChanged: (v) => setState(() => _isFavorite = v),
            ),
            const SizedBox(height: AppSpacing.md),
            FormSection(
              label: 'Tags',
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
                    onPressed: _createNewTag,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: _isEditing ? 'Save Changes' : 'Add Person',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
