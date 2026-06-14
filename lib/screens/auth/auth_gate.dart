// lib/screens/auth/auth_gate.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:time_tracker/screens/auth/lock_screen.dart';
import 'package:time_tracker/screens/auth/setup_password_screen.dart';
import 'package:time_tracker/screens/main_screen.dart';
import 'package:time_tracker/services/auth_service.dart';

/// Routes between the auth screens and the app based on [AuthService.status].
///
/// Transitions happen automatically because [AuthService] is a [ChangeNotifier]
/// — no manual navigation is required.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, auth, _) {
        switch (auth.status) {
          case AuthStatus.unknown:
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          case AuthStatus.needsSetup:
            return const SetupPasswordScreen();
          case AuthStatus.locked:
            return const LockScreen();
          case AuthStatus.unlocked:
            return const MainScreen();
        }
      },
    );
  }
}
