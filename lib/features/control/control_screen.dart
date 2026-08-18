import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/curtain_position.dart';
import '../../providers/providers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/offline_notice.dart';
import 'widgets/recalibrate_sheet.dart';

/// Control (Manual): where the user moves the curtain. Writes to `control/`
/// (Section 5.2). All controls disable when the controller is offline.
class ControlScreen extends ConsumerStatefulWidget {
  const ControlScreen({super.key});

  @override
  ConsumerState<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends ConsumerState<ControlScreen> {
  /// The slider value while the user is dragging. Null means "follow the live
  /// position from the device".
  double? _dragTarget;

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Couldn\'t reach your curtain. Try again in a moment.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(deviceOnlineProvider);
    final position = ref.watch(positionProvider).value ?? CurtainPosition.empty;
    final repo = ref.read(curtainRepositoryProvider);

    final sliderValue = _dragTarget ?? position.current;

    return Scaffold(
      appBar: AppBar(title: const Text('Control')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            if (!online) ...[const OfflineNotice(), const SizedBox(height: 20)],
            _StateBanner(position: position),
            const SizedBox(height: 20),
            _PrimaryActions(
              enabled: online,
              moving: position.state.isMoving,
              onOpen: () => _guard(repo.open),
              onStop: () => _guard(repo.stop),
              onClose: () => _guard(repo.close),
            ),
            const SizedBox(height: 24),
            _PositionControl(
              enabled: online,
              value: sliderValue,
              livePosition: position.current,
              dragging: _dragTarget != null,
              onChanged: (v) => setState(() => _dragTarget = v),
              onChangeEnd: (v) async {
                await _guard(() => repo.goTo(v.round()));
                if (mounted) setState(() => _dragTarget = null);
              },
            ),
            const SizedBox(height: 16),
            _MismatchNudge(enabled: online),
          ],
        ),
      ),
    );
  }
}

/// The escape hatch for when the controller's idea of the position has drifted
/// from the real curtain — after a power blip mid-move, or a skipped step.
class _MismatchNudge extends StatelessWidget {
  const _MismatchNudge({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: enabled ? () => showRecalibrateSheet(context) : null,
        child: Row(
          children: [
            Icon(Icons.build_circle_outlined, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Not where it says it is?', style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Tell KARMAR where the curtain really is.',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    );
  }
}

class _StateBanner extends StatelessWidget {
  const _StateBanner({required this.position});

  final CurtainPosition position;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Curtain is', style: text.bodySmall),
                const SizedBox(height: 2),
                Text(position.state.label, style: text.titleLarge),
              ],
            ),
          ),
          Text('${position.current.round()}%', style: text.displayMedium),
        ],
      ),
    );
  }
}

class _PrimaryActions extends StatelessWidget {
  const _PrimaryActions({
    required this.enabled,
    required this.moving,
    required this.onOpen,
    required this.onStop,
    required this.onClose,
  });

  final bool enabled;
  final bool moving;
  final VoidCallback onOpen;
  final VoidCallback onStop;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    // IntrinsicHeight so the three actions stay equal height without stretching
    // to the unbounded height of the surrounding ListView.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.keyboard_arrow_up_rounded,
              label: 'Open',
              onTap: enabled ? onOpen : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.stop_rounded,
              label: 'Stop',
              // Keep STOP prominent while moving (Section 5.2).
              emphasised: moving,
              onTap: enabled ? onStop : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.keyboard_arrow_down_rounded,
              label: 'Close',
              onTap: enabled ? onClose : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasised = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = onTap == null;
    final bg = emphasised
        ? AppColors.sun
        : (isDark ? AppColors.duskSurface : AppColors.linen);
    final fg = emphasised
        ? AppColors.dusk
        : Theme.of(context).colorScheme.onSurface;

    return Opacity(
      opacity: disabled ? 0.4 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        elevation: emphasised ? 0 : (isDark ? 0 : 1),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              children: [
                Icon(icon, size: 30, color: fg),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PositionControl extends StatelessWidget {
  const _PositionControl({
    required this.enabled,
    required this.value,
    required this.livePosition,
    required this.dragging,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final bool enabled;
  final double value;
  final double livePosition;
  final bool dragging;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = context.semantic.muted;

    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Set position', style: text.titleMedium),
                const Spacer(),
                Text('${value.round()}%', style: text.titleMedium),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              dragging
                  ? 'Release to move the curtain here'
                  : 'Drag to choose how far open',
              style: text.bodySmall,
            ),
            const SizedBox(height: 8),
            Slider(
              value: value.clamp(0, 100),
              min: 0,
              max: 100,
              divisions: 100,
              label: '${value.round()}%',
              onChanged: enabled ? onChanged : null,
              onChangeEnd: enabled ? onChangeEnd : null,
            ),
            // Show the live device position so the user sees the curtain catch
            // up to the target (Section 5.2).
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(Icons.my_location_rounded, size: 13, color: muted),
                  const SizedBox(width: 6),
                  Text(
                    'Now at ${livePosition.round()}%',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
