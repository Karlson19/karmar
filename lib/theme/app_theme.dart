import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Builds the light and dark [ThemeData] for KARMAR from the Daylight palette.
///
/// Typography (Section 6):
///  - Display / headings: Fraunces (heavy, warm) — big position %, screen titles.
///  - Body / UI: Inter — labels, buttons, rows, settings.
///  - Data / captions: Inter, smaller & tighter — raw values and timestamps.
abstract final class AppTheme {
  static const double radius = 20;
  static const double radiusSmall = 14;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.sun,
          brightness: brightness,
        ).copyWith(
          primary: AppColors.sun,
          onPrimary: AppColors.dusk,
          secondary: AppColors.sun,
          surface: isLight ? AppColors.linen : AppColors.duskSurface,
          onSurface: isLight ? AppColors.dusk : AppColors.sky,
          error: const Color(0xFFB3452F),
        );

    final onBg = isLight ? AppColors.dusk : AppColors.sky;
    final muted = isLight ? AppColors.slate : const Color(0xFF9AA6B4);

    // Body/UI text in Inter, screen titles in Fraunces.
    final baseText = GoogleFonts.interTextTheme(
      isLight ? ThemeData.light().textTheme : ThemeData.dark().textTheme,
    );

    final textTheme = baseText
        .copyWith(
          // Hero position percentage & big display.
          displayLarge: GoogleFonts.fraunces(
            fontSize: 72,
            fontWeight: FontWeight.w600,
            height: 1.0,
            letterSpacing: -1,
            color: onBg,
          ),
          displayMedium: GoogleFonts.fraunces(
            fontSize: 48,
            fontWeight: FontWeight.w600,
            color: onBg,
          ),
          // Screen titles — calm, not shouty.
          headlineSmall: GoogleFonts.fraunces(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            color: onBg,
          ),
          titleLarge: GoogleFonts.fraunces(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: onBg,
          ),
          titleMedium: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: onBg,
          ),
          bodyLarge: GoogleFonts.inter(fontSize: 16, color: onBg),
          bodyMedium: GoogleFonts.inter(fontSize: 14, color: onBg),
          // Data / captions — tighter tracking.
          bodySmall: GoogleFonts.inter(
            fontSize: 12,
            letterSpacing: -0.1,
            color: muted,
          ),
          labelLarge: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(bodyColor: onBg, displayColor: onBg);

    final scaffoldBg = isLight ? AppColors.sky : AppColors.dusk;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
        foregroundColor: onBg,
      ),
      cardTheme: CardThemeData(
        elevation: isLight ? 2 : 0,
        color: isLight ? AppColors.linen : AppColors.duskSurface,
        shadowColor: isLight ? const Color(0x22334155) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.sun,
          foregroundColor: AppColors.dusk,
          minimumSize: const Size(0, 52),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.sun,
          foregroundColor: AppColors.dusk,
          minimumSize: const Size(0, 52),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.sun),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? Colors.white : AppColors.duskSurfaceHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: muted.withValues(alpha: 0.25)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: const BorderSide(color: AppColors.sun, width: 2),
        ),
        labelStyle: TextStyle(color: muted),
        hintStyle: TextStyle(color: muted),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.sun : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.sun.withValues(alpha: 0.4)
              : null,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.sun,
        thumbColor: AppColors.sun,
        inactiveTrackColor: muted.withValues(alpha: 0.25),
        overlayColor: AppColors.sun.withValues(alpha: 0.15),
        trackHeight: 6,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isLight ? AppColors.linen : AppColors.duskSurface,
        indicatorColor: AppColors.sun.withValues(alpha: 0.22),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => GoogleFonts.inter(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? onBg : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppColors.dusk : muted,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: muted.withValues(alpha: 0.18),
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? AppColors.dusk : AppColors.duskSurfaceHigh,
        contentTextStyle: GoogleFonts.inter(color: AppColors.sky),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
      ),
      extensions: [AppSemanticColors(muted: muted, connected: AppColors.leaf)],
    );
  }
}

/// Semantic colours that aren't part of [ColorScheme] but are used across the app.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({required this.muted, required this.connected});

  final Color muted;
  final Color connected;

  @override
  AppSemanticColors copyWith({Color? muted, Color? connected}) =>
      AppSemanticColors(
        muted: muted ?? this.muted,
        connected: connected ?? this.connected,
      );

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      muted: Color.lerp(muted, other.muted, t)!,
      connected: Color.lerp(connected, other.connected, t)!,
    );
  }
}

/// Convenience accessor for [AppSemanticColors].
extension AppThemeX on BuildContext {
  AppSemanticColors get semantic =>
      Theme.of(this).extension<AppSemanticColors>()!;
}
