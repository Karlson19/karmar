import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/curtain_settings.dart';
import '../../models/device_status.dart';
import '../../providers/auth_providers.dart';
import '../../providers/providers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../utils/relative_time.dart';
import '../routines/routine_providers.dart';
import '../voice/background/background_wake_service.dart';
import '../voice/wake_word_controller.dart';
import '../weather/weather_providers.dart';
import 'widgets/settings_section.dart';
import 'widgets/wifi_bars.dart';

/// Settings: automation rules, device info, account (Section 5.4).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int? _luxDrag;
  double? _tempDrag;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value ?? CurtainSettings.empty;
    final device = ref.watch(deviceProvider).value ?? DeviceStatus.empty;
    final currentLux = ref.watch(sensorsProvider).value?.lux;
    final currentTemp = ref.watch(sensorsProvider).value?.temperature;
    final repo = ref.read(curtainRepositoryProvider);
    final text = Theme.of(context).textTheme;

    final luxValue = (_luxDrag ?? settings.luxThreshold).toDouble();
    final tempValue = _tempDrag ?? settings.tempThreshold;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            // ---- Automation ----
            SettingsSection(
              title: 'Automation',
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: settings.automationEnabled,
                    onChanged: (v) => repo.setAutomationEnabled(v),
                    title: Text('Automatic curtain', style: text.titleMedium),
                    subtitle: const Text(
                      'Let the curtain respond to light and heat automatically.',
                    ),
                  ),
                  const SizedBox(height: 4),
                  _ModeChip(mode: settings.mode),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // ---- Light threshold ----
            SettingsSection(
              title: 'Light threshold',
              child: _ThresholdSlider(
                enabled: settings.automationEnabled,
                description:
                    'Close the curtain when the room gets brighter than this.',
                value: luxValue,
                min: 0,
                max: 4095,
                divisions: 4095,
                valueLabel: luxValue.round().toString(),
                reference: currentLux == null ? null : 'Right now: $currentLux',
                onChanged: (v) => setState(() => _luxDrag = v.round()),
                onChangeEnd: (v) async {
                  await repo.setLuxThreshold(v.round());
                  if (mounted) setState(() => _luxDrag = null);
                },
              ),
            ),
            const SizedBox(height: 8),

            // ---- Temperature threshold ----
            SettingsSection(
              title: 'Temperature threshold',
              child: _ThresholdSlider(
                enabled: settings.automationEnabled,
                description:
                    'Close the curtain when the room gets hotter than this.',
                value: tempValue.clamp(10, 40),
                min: 10,
                max: 40,
                divisions: 60,
                valueLabel: '${tempValue.toStringAsFixed(1)}°',
                reference: currentTemp == null
                    ? null
                    : 'Right now: ${currentTemp.toStringAsFixed(1)}°',
                onChanged: (v) => setState(() => _tempDrag = v),
                onChangeEnd: (v) async {
                  await repo.setTempThreshold(
                    double.parse(v.toStringAsFixed(1)),
                  );
                  if (mounted) setState(() => _tempDrag = null);
                },
              ),
            ),
            const SizedBox(height: 8),

            // ---- Always-on listening ----
            SettingsSection(
              title: 'Voice',
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: ref.watch(wakeWordProvider).isOn,
                onChanged: (v) async {
                  final result = await ref
                      .read(wakeWordProvider.notifier)
                      .setEnabled(v);
                  if (!context.mounted ||
                      !v ||
                      result == WakeSetupResult.started) {
                    return;
                  }
                  final message = switch (result) {
                    WakeSetupResult.microphoneDenied =>
                      'KARMAR needs the microphone to hear its name. Allow it, '
                          'then turn this back on.',
                    WakeSetupResult.notificationDenied =>
                      'Android needs KARMAR to show a notification while it '
                          'listens. Allow notifications, then try again.',
                    _ =>
                      "Couldn't start listening. Check KARMAR's microphone and "
                          'notification permissions in your phone settings.',
                  };
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(message)));
                },
                title: Text('Listen for "KARMAR"', style: text.titleMedium),
                subtitle: const Text(
                  'Say "KARMAR, open the curtain" any time — even with the app '
                  'closed. Keeps the microphone open and shows an ongoing '
                  'notification, so it uses noticeably more battery.',
                ),
              ),
            ),
            const SizedBox(height: 8),

            // ---- Weather pre-emption (spec 3.3, default off) ----
            SettingsSection(
              title: 'Weather',
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: ref.watch(weatherEnabledProvider),
                onChanged: (v) =>
                    ref.read(weatherEnabledProvider.notifier).set(v),
                title: Text(
                  'Look ahead at the weather',
                  style: text.titleMedium,
                ),
                subtitle: const Text(
                  'KARMAR checks the forecast and offers to close the curtain '
                  'before a hot, clear spell. It always asks first.',
                ),
              ),
            ),
            const SizedBox(height: 8),

            // ---- Learned routines (spec 3.2: inspectable, not mysterious) ----
            SettingsSection(
              title: 'Learned routines',
              child: _LearnedRoutines(),
            ),
            const SizedBox(height: 8),

            // ---- Device ----
            SettingsSection(
              title: 'Device',
              child: _DeviceInfo(device: device),
            ),
            const SizedBox(height: 8),

            // ---- Account ----
            SettingsSection(title: 'Account', child: _AccountInfo()),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.mode});
  final String mode;

  @override
  Widget build(BuildContext context) {
    final isAuto = mode == 'auto';
    final color = isAuto ? AppColors.sun : context.semantic.muted;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          isAuto ? 'Mode: Auto' : 'Mode: Manual',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ThresholdSlider extends StatelessWidget {
  const _ThresholdSlider({
    required this.enabled,
    required this.description,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.reference,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final bool enabled;
  final String description;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final String? reference;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(description, style: text.bodyMedium)),
              const SizedBox(width: 8),
              Text(valueLabel, style: text.titleMedium),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: valueLabel,
            onChanged: enabled ? onChanged : null,
            onChangeEnd: enabled ? onChangeEnd : null,
          ),
          if (reference != null) Text(reference!, style: text.bodySmall),
        ],
      ),
    );
  }
}

class _DeviceInfo extends StatelessWidget {
  const _DeviceInfo({required this.device});
  final DeviceStatus device;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _InfoRow(
          label: 'Status',
          trailing: Text(
            device.online ? 'Connected' : 'Offline',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: device.online ? AppColors.leaf : context.semantic.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _InfoRow(
          label: 'Wi-Fi signal',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                device.wifiQuality.label,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(width: 8),
              WifiBars(quality: device.wifiQuality),
            ],
          ),
        ),
        _InfoRow(
          label: 'Firmware',
          trailing: Text(
            device.firmwareVersion,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        _InfoRow(
          label: 'Last seen',
          trailing: Text(
            relativeTime(device.lastSeen),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

/// What the app has worked out about the user's habits (v2 spec 3.2). Shown so
/// the learning is inspectable rather than mysterious.
class _LearnedRoutines extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(learnedRoutinesProvider);
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    if (routines.isEmpty) {
      return Text(
        'Nothing yet. Once you open or close the curtain at a regular time, '
        'KARMAR will notice and offer to do it for you.',
        style: text.bodyMedium?.copyWith(color: muted),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in routines) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(
                  r.command == 'OPEN'
                      ? Icons.wb_sunny_rounded
                      : Icons.nightlight_round,
                  size: 18,
                  color: AppColors.sun,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r.verb[0].toUpperCase()}${r.verb.substring(1)} at '
                        '${r.timeLabel}',
                        style: text.bodyLarge,
                      ),
                      Text(
                        '${r.daysLabel} · seen ${r.occurrences} times · '
                        'within ${r.stdDev.round()} min',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (r != routines.last)
            Divider(height: 1, color: muted.withValues(alpha: 0.15)),
        ],
      ],
    );
  }
}

class _AccountInfo extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    return Column(
      children: [
        _InfoRow(
          label: 'Signed in as',
          trailing: Flexible(
            child: Text(
              user?.email ?? '—',
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 50),
              foregroundColor: context.semantic.muted,
              side: BorderSide(
                color: context.semantic.muted.withValues(alpha: 0.4),
              ),
            ),
            onPressed: () => ref.read(authServiceProvider).signOut(),
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: const Text('Sign out'),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.trailing});
  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          trailing,
        ],
      ),
    );
  }
}
