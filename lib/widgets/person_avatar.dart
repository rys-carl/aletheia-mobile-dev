import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/core/theme/app_colors.dart';
import 'package:aletheia_dev/data/providers/repository_providers.dart';

/// Circular avatar for a person: renders their local photo if available,
/// otherwise shows their initials on a soft sage surface.
class PersonAvatar extends ConsumerWidget {
  const PersonAvatar({
    super.key,
    required this.name,
    this.photoPath,
    this.radius = 24,
  });

  final String name;
  final String? photoPath;
  final double radius;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = photoPath;
    if (stored == null || stored.isEmpty) {
      return _InitialsCircle(initials: _initials, radius: radius);
    }

    final mediaService = ref.watch(localMediaServiceProvider);
    return FutureBuilder<String>(
      future: mediaService.resolvePath(stored),
      builder: (context, snapshot) {
        final resolved = snapshot.data;
        if (resolved == null) {
          return _InitialsCircle(initials: _initials, radius: radius);
        }
        final file = File(resolved);
        if (!file.existsSync()) {
          return _InitialsCircle(initials: _initials, radius: radius);
        }
        return CircleAvatar(
          radius: radius,
          backgroundColor: AppColors.primarySoft,
          backgroundImage: FileImage(file),
        );
      },
    );
  }
}

class _InitialsCircle extends StatelessWidget {
  const _InitialsCircle({required this.initials, required this.radius});

  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primarySoft,
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
