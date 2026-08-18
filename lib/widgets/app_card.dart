import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A soft, rounded surface used for every card in the app. Gentle shadow on
/// light, elevation-via-surface on dark (Section 6).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: Padding(padding: padding, child: child),
            ),
    );
    return card;
  }
}
