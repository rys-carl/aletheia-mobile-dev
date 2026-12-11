import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/app.dart';
import 'package:aletheia_dev/core/services/notification_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    const ProviderScope(
      child: AletheiaApp(),
    ),
  );

  // Initialize local notifications after the first frame so startup never
  // stalls on the native splash screen.
  unawaited(
    NotificationService.init().catchError((Object e) {
      debugPrint('NotificationService.init failed: $e');
    }),
  );
}
