import 'package:flutter/material.dart';

/// The "Daylight" palette. Every colour in the app derives from these tokens.
/// See Section 6 of the build spec. Amber (`sun`) is the single accent — do not
/// introduce a second one.
abstract final class AppColors {
  /// Pale daylight — primary light background.
  static const sky = Color(0xFFEAF2F8);

  /// Deep evening blue — primary dark background and dark-theme text.
  static const dusk = Color(0xFF1B2230);

  /// Warm amber — the single accent (sunlight through fabric). Used sparingly:
  /// the hero, the primary action, active states.
  static const sun = Color(0xFFF2A65A);

  /// Soft warm neutral for cards on the light theme.
  static const linen = Color(0xFFF6F1E7);

  /// Muted secondary text and inactive icons.
  static const slate = Color(0xFF5A6472);

  /// Positive / connected status only.
  static const leaf = Color(0xFF4C9A7C);

  // ---- Derived surfaces (kept neutral so the amber reads) ----

  /// A lifted card surface on the dark theme (elevation via lighter surface,
  /// not harsh borders).
  static const duskSurface = Color(0xFF232B3B);
  static const duskSurfaceHigh = Color(0xFF2C3547);

  /// Cool shade behind the curtain slats when closed (dark side of the room).
  static const shadeLight = Color(0xFFBFCAD6);
  static const shadeDark = Color(0xFF141A26);
}
