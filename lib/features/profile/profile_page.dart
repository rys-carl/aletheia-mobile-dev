import 'package:flutter/material.dart';

import 'package:aletheia_dev/core/services/profile_service.dart';
import 'package:aletheia_dev/core/services/supabase_client.dart';
import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/features/profile/change_password_page.dart';
import 'package:aletheia_dev/features/profile/recently_deleted_page.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/confirm_dialog.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';
import 'package:aletheia_dev/widgets/section_card.dart';
import 'package:aletheia_dev/widgets/skeleton.dart';

/// Expanded profile: display name, memory stats, recently deleted, change
/// password, delete account, and log out.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  ProfileData _profile = const ProfileData();
  ProfileStats? _stats;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        ProfileService.fetchProfile(),
        ProfileService.fetchStats(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as ProfileData;
        _stats = results[1] as ProfileStats;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAppSnackBar(context, 'Could not load profile: $e');
    }
  }

  Future<void> _editDisplayName() async {
    if (_busy) return;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _DisplayNameDialog(initial: _profile.displayName ?? ''),
    );
    if (saved == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ProfileService.updateDisplayName(saved);
      if (!mounted) return;
      setState(() {
        final trimmed = saved.trim();
        _profile = ProfileData(
          displayName: trimmed.isEmpty ? null : trimmed,
        );
      });
      showAppSnackBar(context, 'Display name updated');
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Could not update name: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openChangePassword() {
    if (_busy) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChangePasswordPage()),
    );
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Account?',
      message:
          'This will permanently delete your account, all memories, albums, and photos. This cannot be undone.',
      confirmLabel: 'Delete Account',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      final navigator = Navigator.of(context);
      await ProfileService.deleteAccount();
      navigator.popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showAppSnackBar(context, 'Could not delete account: $e');
      }
    }
  }

  Future<void> _logOut() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: 'You can log back in any time.',
      confirmLabel: 'Log Out',
      icon: Icons.logout,
      destructive: false,
    );
    if (!confirmed || !mounted) return;

    final navigator = Navigator.of(context);
    await supabase.auth.signOut();
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final email = supabase.auth.currentUser?.email ?? '';
    final displayName = _profile.displayName;
    final initial = (displayName != null && displayName.isNotEmpty)
        ? displayName[0].toUpperCase()
        : (email.isEmpty ? '?' : email[0].toUpperCase());

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      initial,
                      style: textTheme.headlineMedium?.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        (displayName != null && displayName.isNotEmpty)
                            ? displayName
                            : 'Add display name',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: (displayName != null && displayName.isNotEmpty)
                              ? AppColors.textPrimary
                              : AppColors.textHint,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit display name',
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      onPressed: _editDisplayName,
                    ),
                  ],
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: AppSpacing.xl),
                if (_loading && _stats == null)
                  const SkeletonBox(height: 82, borderRadius: AppRadius.lgAll)
                else if (_stats != null)
                  SectionCard(
                    child: Row(
                      children: [
                        _StatCell(label: 'Memories', count: _stats!.memories),
                        _StatCell(label: 'Photos', count: _stats!.photos),
                        _StatCell(label: 'Places', count: _stats!.places),
                        _StatCell(label: 'Albums', count: _stats!.albums),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.delete_outline,
                          color: AppColors.primary,
                        ),
                        title: const Text('Recently Deleted'),
                        subtitle:
                            const Text('Restore or permanently delete memories'),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: AppColors.textHint,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RecentlyDeletedPage(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.lock_outline,
                          color: AppColors.primary,
                        ),
                        title: const Text('Change Password'),
                        subtitle: const Text('Update your account password'),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: AppColors.textHint,
                        ),
                        onTap: _openChangePassword,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.person_remove_outlined,
                          color: AppColors.danger,
                        ),
                        title: const Text(
                          'Delete Account',
                          style: TextStyle(color: AppColors.danger),
                        ),
                        subtitle: const Text(
                          'Permanently remove your account and data',
                        ),
                        onTap: _deleteAccount,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                PrimaryButton(
                  label: 'Log Out',
                  onPressed: _logOut,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            '$count',
            style: textTheme.titleLarge?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DisplayNameDialog extends StatefulWidget {
  const _DisplayNameDialog({required this.initial});

  final String initial;

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Display Name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: const InputDecoration(hintText: 'Enter your name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
