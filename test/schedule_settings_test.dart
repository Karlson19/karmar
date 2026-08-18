import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:karmar/features/schedule/schedule_screen.dart';
import 'package:karmar/features/settings/settings_screen.dart';
import 'package:karmar/models/curtain_settings.dart';
import 'package:karmar/models/schedule_entry.dart';
import 'package:karmar/providers/auth_providers.dart';
import 'package:karmar/providers/providers.dart';
import 'package:karmar/theme/app_theme.dart';

import 'support/fake_repository.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget harness(Widget screen, FakeCurtainRepository repo) {
    return ProviderScope(
      overrides: [
        curtainRepositoryProvider.overrideWithValue(repo),
        // Avoid touching FirebaseAuth.instance in tests.
        authStateProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: screen),
    );
  }

  testWidgets('Schedule: empty state invites adding one', (tester) async {
    await tester.pumpWidget(
      harness(const ScheduleScreen(), FakeCurtainRepository()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No schedules yet'), findsOneWidget);
    expect(find.text('Add schedule'), findsOneWidget);
  });

  testWidgets('Schedule: lists an existing schedule row', (tester) async {
    final repo = FakeCurtainRepository(
      curSchedules: [
        ScheduleEntry.fromMap('a', {
          'openTime': '07:30',
          'closeTime': '18:00',
          'enabled': true,
          'days': {for (final k in scheduleDayKeys) k: true},
        }),
      ],
    );
    await tester.pumpWidget(harness(const ScheduleScreen(), repo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('07:30'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('Every day'), findsOneWidget);
  });

  testWidgets('Settings: renders automation, thresholds and account', (
    tester,
  ) async {
    final repo = FakeCurtainRepository(
      curSettings: const CurtainSettings(
        mode: 'auto',
        automationEnabled: true,
        luxThreshold: 2500,
        tempThreshold: 28,
      ),
    );
    await tester.pumpWidget(harness(const SettingsScreen(), repo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Automatic curtain'), findsOneWidget);
    expect(find.text('Light threshold'), findsOneWidget);
    expect(find.text('Temperature threshold'), findsOneWidget);
    expect(find.text('Mode: Auto'), findsOneWidget);

    // Account / Sign out sits below the fold — scroll it into view.
    await tester.scrollUntilVisible(
      find.text('Sign out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sign out'), findsOneWidget);
  });
}
