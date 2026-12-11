import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/core/utils/date_format.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';
import 'package:aletheia_dev/data/services/backup_service.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';
import 'package:aletheia_dev/widgets/section_card.dart';

/// User-initiated local backup export and restore screen.
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  bool _exporting = false;
  bool _importing = false;

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      final result =
          await ref.read(backupServiceProvider).exportArchiveBytes();
      final stamp = dateOnly(DateTime.now());
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Save Aletheia Backup',
        fileName: 'aletheia-backup-$stamp.zip',
        bytes: result.zipBytes,
      );
      if (!mounted) return;
      if (savedPath != null) {
        showAppSnackBar(
          context,
          'Exported ${result.peopleCount} people, ${result.memoriesCount} memories, and ${result.mediaCount} photos.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _pickAndImportBackup() async {
    setState(() => _importing = true);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (picked.isEmpty) return;

      final file = picked.single;
      if (file.path == null) {
        if (mounted) showAppSnackBar(context, 'Could not read selected file.');
        return;
      }
      final bytes = await File(file.path!).readAsBytes();

      final service = ref.read(backupServiceProvider);
      final preview = service.inspectBackup(bytes);
      if (!mounted) return;

      final mode = await _confirmImportDialog(preview);
      if (mode == null || !mounted) return;

      final result = await service.importBackup(bytes, mode: mode);
      if (!mounted) return;

      final missingNote = result.mediaMissing > 0
          ? ' (${result.mediaMissing} missing photo(s) skipped)'
          : '';
      showAppSnackBar(
        context,
        'Restored ${result.peopleImported} people and ${result.memoriesImported} memories$missingNote.',
      );
    } on BackupFormatException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message);
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Import failed: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<BackupImportMode?> _confirmImportDialog(BackupPreview preview) {
    return showDialog<BackupImportMode>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Restore Backup (v${preview.formatVersion})',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'People: ${preview.peopleCount}\n'
                  'Memories: ${preview.memoriesCount}\n'
                  'Tags: ${preview.tagsCount} · Reminders: ${preview.remindersCount}\n'
                  'Photos included: ${preview.mediaFoundCount}'
                  '${preview.mediaMissingCount > 0 ? ' (${preview.mediaMissingCount} missing — records will still restore)' : ''}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                PrimaryButton(
                  label: 'Merge (skip existing IDs)',
                  onPressed: () => Navigator.pop(
                    dialogContext,
                    BackupImportMode.mergeSkipExisting,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: () => Navigator.pop(
                    dialogContext,
                    BackupImportMode.replaceAll,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  child: const Text('Replace local archive'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Your archive is stored locally on this device. Export a single unencrypted .zip backup to preserve or move your memories.',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Export Archive',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Packages people, memories, tags, reminders, and attached photos into a versioned .zip file.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Export Backup (.zip)',
                  loading: _exporting,
                  onPressed: _importing ? null : _exportBackup,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Restore Archive',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Validates backup structure and checksum before importing. Backups without media files are also supported.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: (_exporting || _importing)
                      ? null
                      : _pickAndImportBackup,
                  child: _importing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Choose Backup File (.zip)'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
