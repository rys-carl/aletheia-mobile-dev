import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aletheia_dev/app.dart';
import 'package:aletheia_dev/core/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();

  runApp(
    const ProviderScope(
      child: AletheiaApp(),
    ),
  );
}
