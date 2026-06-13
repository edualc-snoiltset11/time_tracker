// Basic smoke test for the Time Tracker app.
//
// Verifies the app boots and renders its MaterialApp shell. The startup UI is
// gated by AuthService/AuthGate, so the providers from main.dart are recreated
// here. flutter_secure_storage has no backend under `flutter test`, so the
// service degrades to "not configured" and the gate shows the setup flow.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:time_tracker/database/database.dart';
import 'package:time_tracker/main.dart';
import 'package:time_tracker/services/auth_service.dart';

void main() {
  testWidgets('App boots and renders its MaterialApp shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>(
            create: (_) => AppDatabase(),
            dispose: (_, db) => db.close(),
          ),
          ChangeNotifierProvider<AuthService>(
            create: (_) => AuthService()..init(),
          ),
        ],
        child: const MyApp(),
      ),
    );

    // Let the async init() settle without waiting on the loading spinner's
    // never-ending animation.
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
