import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:karmar/features/control/control_screen.dart';
import 'package:karmar/models/curtain_position.dart';
import 'package:karmar/models/device_status.dart';
import 'package:karmar/providers/providers.dart';
import 'package:karmar/theme/app_theme.dart';

import 'support/fake_repository.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget harness(FakeCurtainRepository repo) {
    return ProviderScope(
      overrides: [curtainRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(theme: AppTheme.light(), home: const ControlScreen()),
    );
  }

  testWidgets('online: shows actions and OPEN writes a command', (
    tester,
  ) async {
    final repo = FakeCurtainRepository(
      curDevice: const DeviceStatus(
        online: true,
        lastSeen: 0,
        wifiStrength: -60,
        firmwareVersion: '1.0.0',
      ),
      curPosition: const CurtainPosition(
        current: 40,
        steps: 400,
        state: CurtainState.partial,
      ),
    );

    await tester.pumpWidget(harness(repo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(repo.commands, contains('OPEN'));
  });

  testWidgets('offline: shows notice and OPEN is disabled', (tester) async {
    final repo = FakeCurtainRepository(curDevice: DeviceStatus.empty);

    await tester.pumpWidget(harness(repo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('controller is offline'), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(repo.commands, isEmpty); // disabled while offline
  });
}
