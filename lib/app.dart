import 'package:flutter/material.dart';

import 'features/auth/auth_gate.dart';
import 'features/setup/firebase_setup_screen.dart';
import 'features/splash/splash_screen.dart';
import 'theme/app_theme.dart';

class KarmarApp extends StatelessWidget {
  const KarmarApp({super.key, this.initError});

  /// Non-null when `Firebase.initializeApp()` failed (usually a missing
  /// google-services config). We show a calm setup screen instead of crashing.
  final Object? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KARMAR',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      // The curtain-reveal splash plays first; auth resolves behind it, so the
      // user lands straight on the right screen when the curtains finish.
      home: SplashScreen(
        next: initError == null
            ? const AuthGate()
            : FirebaseSetupScreen(error: initError!),
      ),
    );
  }
}
