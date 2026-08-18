import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Shown when Firebase can't initialise — almost always a missing
/// `google-services.json`. Speaks to the developer (Karl & Marcel) in the app's
/// own calm voice rather than dumping a stack trace.
class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wb_sunny_outlined,
                size: 56,
                color: AppColors.sun,
              ),
              const SizedBox(height: 20),
              Text(
                'Almost there',
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'KARMAR can\'t reach Firebase yet. Add your '
                'google-services.json to android/app/ and make sure Realtime '
                'Database and Email/Password auth are enabled, then restart '
                'the app.',
                style: text.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
