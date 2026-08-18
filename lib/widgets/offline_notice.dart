import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The one offline line, shown on Home and Control when the controller is
/// offline (Sections 5.1 & 5.2). Same copy everywhere.
class OfflineNotice extends StatelessWidget {
  const OfflineNotice({super.key});

  static const message =
      'Your curtain controller is offline. Controls will resume when it '
      'reconnects.';

  @override
  Widget build(BuildContext context) {
    final muted = context.semantic.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: muted.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 20, color: muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: muted, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
