import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:aletheia_dev/core/services/supabase_client.dart';
import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/widgets/app_snack_bar.dart';
import 'package:aletheia_dev/widgets/form_section.dart';
import 'package:aletheia_dev/widgets/password_rules.dart';
import 'package:aletheia_dev/widgets/primary_button.dart';

/// Shown when Supabase emits [AuthChangeEvent.passwordRecovery] from a
/// deep-linked reset email.
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _saving = false;
  bool _hidePassword = true;
  bool _hideConfirm = true;
  String? _error;

  bool get _hasSession => supabase.auth.currentSession != null;

  @override
  void initState() {
    super.initState();
    if (!_hasSession) {
      _error =
          'This recovery link is invalid or has expired. Please request a new reset email from Log In.';
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  PasswordRulesCheck get _rules =>
      PasswordRulesCheck(_password.text, _confirm.text);

  Future<void> _backToLogin() async {
    if (_saving) return;
    await supabase.auth.signOut();
    if (!mounted) return;
    widget.onComplete();
  }

  Future<void> _submit() async {
    if (_saving) return;

    final password = _password.text;
    final confirm = _confirm.text;

    if (password.isEmpty) {
      setState(() => _error = 'Enter a new password.');
      return;
    }
    if (confirm.isEmpty) {
      setState(() => _error = 'Confirm your new password.');
      return;
    }
    if (!_rules.allSatisfied) {
      setState(() => _error = 'Please satisfy all password requirements.');
      return;
    }

    if (!_hasSession) {
      setState(
        () => _error =
            'This recovery link is invalid or has expired. Please request a new reset email from Log In.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await supabase.auth.updateUser(UserAttributes(password: password));
      if (!mounted) return;
      showAppSnackBar(context, 'Password updated successfully.');
      widget.onComplete();
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message.isNotEmpty
              ? e.message
              : 'This recovery link is invalid or has expired.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Check your connection.');
      }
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
        appBar: AppBar(
          title: const Text('Reset Password'),
          actions: [
            TextButton(
              onPressed: _saving ? null : _backToLogin,
              child: const Text('Back to Login'),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Choose a new password',
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Enter and confirm your new password below.',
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
                            tooltip: _hidePassword
                                ? 'Show password'
                                : 'Hide password',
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
                            tooltip: _hideConfirm
                                ? 'Show password'
                                : 'Hide password',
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
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.08),
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: AppColors.danger,
                              size: 20,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                _error!,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    PrimaryButton(
                      label: 'Update Password',
                      loading: _saving,
                      onPressed:
                          (_hasSession && rules.allSatisfied) ? _submit : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
