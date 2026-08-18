import 'package:flutter/material.dart';

import '../../../models/device_status.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';

/// Four little bars showing Wi-Fi strength as a friendly indicator rather than
/// raw dBm (Section 5.4).
class WifiBars extends StatelessWidget {
  const WifiBars({super.key, required this.quality});

  final WifiQuality quality;

  @override
  Widget build(BuildContext context) {
    final active = context.semantic.connected;
    final inactive = context.semantic.muted.withValues(alpha: 0.3);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final on = i < quality.bars;
        return Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Container(
            width: 4,
            height: 6.0 + i * 4,
            decoration: BoxDecoration(
              color: on
                  ? (quality == WifiQuality.weak ? AppColors.sun : active)
                  : inactive,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}
