import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const interfaceFamily = 'DMSans';
  static const editorialFamily = 'PlayfairDisplay';

  static TextTheme build(TextTheme base) {
    return base
        .apply(fontFamily: interfaceFamily)
        .copyWith(
          // Editorial headings
          displayLarge: base.displayLarge?.copyWith(
            fontFamily: editorialFamily,
            fontWeight: FontWeight.w400,
          ),
          displayMedium: base.displayMedium?.copyWith(
            fontFamily: editorialFamily,
            fontWeight: FontWeight.w400,
          ),
          headlineLarge: base.headlineLarge?.copyWith(
            fontFamily: editorialFamily,
            fontWeight: FontWeight.w400,
          ),

          // Interface headings
          headlineMedium: base.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          headlineSmall: base.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),

          // Body and metadata
          bodyLarge: base.bodyLarge?.copyWith(height: 1.5),
          bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
          bodySmall: base.bodySmall?.copyWith(height: 1.4),

          labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        );
  }
}
