import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/data/database/app_database.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/data/repositories/tags_repository.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';

/// Prompts the user to create a new color-tinted tag and returns it, or null.
Future<Tag?> showTagCreatorDialog(BuildContext context, WidgetRef ref) {
  return showDialog<Tag>(
    context: context,
    builder: (_) => _TagCreatorDialog(ref: ref),
  );
}

class _TagCreatorDialog extends StatefulWidget {
  const _TagCreatorDialog({required this.ref});

  final WidgetRef ref;

  @override
  State<_TagCreatorDialog> createState() => _TagCreatorDialogState();
}

class _TagCreatorDialogState extends State<_TagCreatorDialog> {
  final _controller = TextEditingController();
  int _selectedColor = TagsRepository.presetColors.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a tag name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final tag = await widget.ref.read(tagsRepositoryProvider).createTag(
            name: name,
            colorValue: _selectedColor,
          );
      if (mounted) Navigator.of(context).pop(tag);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not create tag.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New Tag',
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'e.g. Family, College, Work',
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Color tint',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final colorVal in TagsRepository.presetColors)
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = colorVal),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(colorVal),
                        shape: BoxShape.circle,
                        border: _selectedColor == colorVal
                            ? Border.all(
                                color: AppColors.textPrimary,
                                width: 2.5,
                              )
                            : null,
                      ),
                      child: _selectedColor == colorVal
                          ? const Icon(
                              Icons.check,
                              size: 16,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Create Tag',
              loading: _saving,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
