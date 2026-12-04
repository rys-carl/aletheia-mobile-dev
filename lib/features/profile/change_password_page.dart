import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:aletheia_dev/core/services/profile_service.dart';
import 'package:aletheia_dev/core/services/supabase_client.dart';
import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/form_section.dart';
import 'package:aletheia_dev/widgets/password_rules.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';

/// Dedicated screen to update the user's password with live validation rules.
/// Signs the user out automatically once the password is changed.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  PasswordRulesCheck get _rules =>
      PasswordRulesCheck(_password.text, _confirm.text);

  Future<void> _submit() async {
    if (!_rules.allSatisfied || _saving) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ProfileService.changePassword(_password.text);
      await supabase.auth.signOut();
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Password updated. Please log in with your new password.',
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not change password: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rules = _rules;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Change Password')),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          children: [
            Text(
              'Create a strong password. You will be logged out after updating it.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FormSection(
              label: 'New Password',
              child: TextField(
                controller: _password,
                obscureText: _hidePassword,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _error = null),
                decoration: InputDecoration(
                  hintText: 'Enter new password',
                  suffixIcon: IconButton(
                    tooltip:
                        _hidePassword ? 'Show password' : 'Hide password',
                    icon: Icon(
                      _hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FormSection(
              label: 'Confirm Password',
              child: TextField(
                controller: _confirm,
                obscureText: _hideConfirm,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Re-enter new password',
                  suffixIcon: IconButton(
                    tooltip: _hideConfirm ? 'Show password' : 'Hide password',
                    icon: Icon(
                      _hideConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _hideConfirm = !_hideConfirm),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            PasswordRulesCard(check: rules),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Update Password',
              loading: _saving,
              onPressed: rules.allSatisfied ? _submit : null,
            ),
          ],
        ),
      ),
    );
  }
}
