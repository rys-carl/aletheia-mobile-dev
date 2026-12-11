import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:aletheia_dev/core/config/app_config.dart';
import 'package:aletheia_dev/core/theme/app_theme.dart';
import 'package:aletheia_dev/features/home/home_shell.dart';

class AletheiaApp extends StatelessWidget {
  const AletheiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: HomeShell(),
      ),
    );
  }
}
