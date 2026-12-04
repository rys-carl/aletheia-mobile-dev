import 'package:flutter/material.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/core/theme/app_dimens.dart';
import 'package:aletheia_dev/widgets/section_card.dart';

/// Evaluates password strength rules shared by Change Password and Reset
/// Password screens.
class PasswordRulesCheck {
  PasswordRulesCheck(this.password, this.confirm)
      : hasMinLength = password.length >= 8,
        hasUppercase = RegExp(r'[A-Z]').hasMatch(password),
        hasLowercase = RegExp(r'[a-z]').hasMatch(password),
        hasDigit = RegExp(r'[0-9]').hasMatch(password),
        hasSpecial =
            RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\\[\]~`]').hasMatch(password),
        matchesConfirm = password.isNotEmpty && password == confirm;

  final String password;
  final String confirm;

  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecial;
  final bool matchesConfirm;

  bool get allSatisfied =>
      hasMinLength &&
      hasUppercase &&
      hasLowercase &&
      hasDigit &&
      hasSpecial &&
      matchesConfirm;
}

/// Live checklist card showing which password rules are satisfied.
class PasswordRulesCard extends StatelessWidget {
  const PasswordRulesCard({super.key, required this.check});

  final PasswordRulesCheck check;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Password requirements',
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _RuleRow(
            label: 'At least 8 characters',
            satisfied: check.hasMinLength,
          ),
          _RuleRow(
            label: 'At least 1 uppercase letter (A-Z)',
            satisfied: check.hasUppercase,
          ),
          _RuleRow(
            label: 'At least 1 lowercase letter (a-z)',
            satisfied: check.hasLowercase,
          ),
          _RuleRow(
            label: 'At least 1 number (0-9)',
            satisfied: check.hasDigit,
          ),
          _RuleRow(
            label: 'At least 1 special character (!@#\$%...)',
            satisfied: check.hasSpecial,
          ),
          _RuleRow(
            label: 'Passwords match',
            satisfied: check.matchesConfirm,
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.label, required this.satisfied});

  final String label;
  final bool satisfied;

  @override
  Widget build(BuildContext context) {
    final color = satisfied ? AppColors.primary : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            satisfied ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 16,
            color: color,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: satisfied ? FontWeight.w600 : FontWeight.w400,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
