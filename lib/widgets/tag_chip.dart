import 'package:flutter/material.dart';

import 'package:aletheia_dev/core/theme/app_dimens.dart';

/// Color-tinted pill for displaying or selecting a user-created tag.
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    required this.colorValue,
    this.selected = false,
    this.onTap,
    this.onDelete,
    this.compact = false,
  });

  final String label;
  final int colorValue;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tint = Color(colorValue);
    final bg = selected ? tint : tint.withValues(alpha: 0.14);
    final fg = selected ? Colors.white : tint;

    return Material(
      color: bg,
      borderRadius: AppRadius.xlAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.xlAll,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? AppSpacing.sm : AppSpacing.md,
            vertical: compact ? 4 : 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onDelete,
                  child: Icon(Icons.close, size: 14, color: fg),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
