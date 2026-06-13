// lib/screens/auth/auth_gate.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:time_tracker/screens/auth/lock_screen.dart';
import 'package:time_tracker/screens/auth/setup_screen.dart';
import 'package:time_tracker/screens/main_screen.dart';
import 'package:time_tracker/services/auth_service.dart';

/// Roots the app and routes between setup, lock, and the main UI based on
/// [AuthService] state. Also re-locks the app when it is backgrounded.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lock on `paused`/`hidden` only — NOT `inactive`. On desktop/mobile,
    // `inactive` fires when an OS dialog (e.g. the image picker used to choose
    // a company logo) takes focus, which would otherwise falsely lock the app.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      context.read<AuthService>().lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    if (!auth.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!auth.isPinConfigured) {
      return const SetupScreen();
    }
    if (auth.isLocked) {
      return const LockScreen();
    }
    return const MainScreen();
  }
}
