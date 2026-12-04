import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:aletheia_dev/core/config/app_config.dart';
import 'package:aletheia_dev/core/services/supabase_client.dart';
import 'package:aletheia_dev/core/theme/app_theme.dart';
import 'package:aletheia_dev/features/auth/login_page.dart';
import 'package:aletheia_dev/features/auth/reset_password_page.dart';
import 'package:aletheia_dev/features/auth/splash_page.dart';
import 'package:aletheia_dev/features/home/home_shell.dart';

class AletheiaApp extends StatelessWidget {
  const AletheiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _AppRoot(),
    );
  }
}

/// Shows the splash screen briefly while listening for auth state changes
/// (including cold-start [AuthChangeEvent.passwordRecovery] deep links), then
/// hands over to [AuthGate].
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  late final Timer _timer;
  late final StreamSubscription<AuthState> _authSub;

  bool _ready = false;
  Session? _session = supabase.auth.currentSession;
  bool _passwordRecovery = false;
  String? _authError;

  @override
  void initState() {
    super.initState();
    _authSub = supabase.auth.onAuthStateChange.listen(
      (data) {
        if (!mounted) return;
        setState(() {
          _session = data.session;
          if (data.event == AuthChangeEvent.passwordRecovery) {
            _passwordRecovery = true;
            _authError = null;
          } else if (data.event == AuthChangeEvent.signedIn) {
            _authError = null;
          } else if (data.event == AuthChangeEvent.signedOut) {
            _passwordRecovery = false;
          }
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        final message = error is AuthException && error.message.isNotEmpty
            ? error.message
            : 'This email link is invalid or has expired. Please request a new one.';
        setState(() {
          _passwordRecovery = false;
          _authError = message;
        });
      },
    );
    _timer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _authSub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: _ready
            ? AuthGate(
                key: const ValueKey('auth'),
                session: _session,
                passwordRecovery: _passwordRecovery,
                authError: _authError,
                onRecoveryDone: () => setState(() => _passwordRecovery = false),
              )
            : const SplashPage(key: ValueKey('splash')),
      ),
    );
  }
}

/// Shows the login page when signed out, password reset on recovery deep-link,
/// and the app when signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.session,
    required this.passwordRecovery,
    required this.onRecoveryDone,
    this.authError,
  });

  final Session? session;
  final bool passwordRecovery;
  final VoidCallback onRecoveryDone;
  final String? authError;

  @override
  Widget build(BuildContext context) {
    if (passwordRecovery) {
      return ResetPasswordPage(onComplete: onRecoveryDone);
    }
    return session == null
        ? LoginPage(initialError: authError)
        : const HomeShell();
  }
}
