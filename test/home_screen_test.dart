import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:karmar/features/home/home_screen.dart';
import 'package:karmar/features/home/widgets/light_curtain.dart';
import 'package:karmar/models/control_state.dart';
import 'package:karmar/models/curtain_position.dart';
import 'package:karmar/models/device_status.dart';
import 'package:karmar/models/sensor_data.dart';
import 'package:karmar/providers/providers.dart';
import 'package:karmar/theme/app_theme.dart';

void main() {
  // Don't hit the network for fonts during tests; fall back to bundled glyphs.
  GoogleFonts.config.allowRuntimeFetching = false;

  // Pump the dashboard on a realistic phone-height surface so the lazily-built
  // ListView lays out all its content (hero, mic button, sensor cards, notices).
  Future<void> pumpHome(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(450, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(home);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Widget harness({
    required CurtainPosition position,
    required SensorData sensors,
    required DeviceStatus device,
    ControlState control = ControlState.empty,
  }) {
    return ProviderScope(
      overrides: [
        positionProvider.overrideWith((ref) => Stream.value(position)),
        sensorsProvider.overrideWith((ref) => Stream.value(sensors)),
        deviceProvider.overrideWith((ref) => Stream.value(device)),
        controlProvider.overrideWith((ref) => Stream.value(control)),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
    );
  }

  testWidgets('renders hero, percent, state and sensor readings', (
    tester,
  ) async {
    await pumpHome(
      tester,
      harness(
        position: const CurtainPosition(
          current: 50,
          steps: 500,
          state: CurtainState.partial,
        ),
        sensors: const SensorData(
          temperature: 28.4,
          humidity: 65,
          lux: 2500,
          lastUpdated: 0,
        ),
        device: const DeviceStatus(
          online: true,
          lastSeen: 0,
          wifiStrength: -62,
          firmwareVersion: '1.0.0',
        ),
      ),
    );

    // The signature widget is present.
    expect(find.byType(LightCurtain), findsOneWidget);
    // Hero percent and state word.
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Partial'), findsOneWidget);
    // Sensor readings.
    expect(find.text('28.4°'), findsOneWidget);
    expect(find.text('65%'), findsOneWidget);
    // Light shown as a friendly label with the raw value beneath.
    expect(find.text('Bright'), findsOneWidget);
    expect(find.text('2500'), findsOneWidget);
    // Connected pill (online device).
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('shows offline notice and pill when device is offline', (
    tester,
  ) async {
    await pumpHome(
      tester,
      harness(
        position: CurtainPosition.empty,
        sensors: SensorData.empty,
        device: DeviceStatus.empty, // online: false
      ),
    );

    expect(find.text('Offline'), findsOneWidget);
    expect(find.textContaining('controller is offline'), findsOneWidget);
  });

  testWidgets('shows the "Moved by" chip attributing the last command', (
    tester,
  ) async {
    await pumpHome(
      tester,
      harness(
        position: const CurtainPosition(
          current: 30,
          steps: 300,
          state: CurtainState.partial,
        ),
        sensors: SensorData.empty,
        device: const DeviceStatus(
          online: true,
          lastSeen: 0,
          wifiStrength: -60,
          firmwareVersion: '1.0.0',
        ),
        control: const ControlState(
          command: 'GOTO',
          targetPosition: 30,
          source: CommandSource.voice,
          timestamp: 0,
        ),
      ),
    );

    expect(find.text('Moved by voice'), findsOneWidget);
  });
}
