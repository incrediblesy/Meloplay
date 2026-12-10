import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class AppThemeData {
  const AppThemeData._();

  static ThemeData build({
    required AppAccent accent,
    required Brightness brightness,
    bool amoledBlack = false,
    bool compactDensity = false,
    ColorScheme? dynamicColorScheme,
  }) {
    final isDark = brightness == Brightness.dark;
    final isMonochrome =
        dynamicColorScheme == null && accent == AppAccents.monochrome;
    final colorScheme =
        dynamicColorScheme ??
        ColorScheme.fromSeed(
          seedColor: accent.seedColor,
          brightness: brightness,
          dynamicSchemeVariant: isMonochrome
              ? DynamicSchemeVariant.monochrome
              : DynamicSchemeVariant.fidelity,
        );

    final ext = MeloplayThemeExtension.fromAccent(
      accent: accent,
      brightness: brightness,
      colorScheme: colorScheme,
      amoledBlack: amoledBlack,
    );

    final scaffoldBg = isDark
        ? (amoledBlack
              ? const Color(0xFF000000)
              : (isMonochrome
                    ? const Color(0xFF0C0C0C)
                    : const Color(0xFF0B0B10)))
        : (isMonochrome ? const Color(0xFFFAFAFA) : const Color(0xFFFAFAFC));
    final sheetSurface = isDark
        ? (amoledBlack
              ? (isMonochrome
                    ? const Color(0xFF0D0D0D)
                    : const Color(0xFF0E0E13))
              : (isMonochrome
                    ? const Color(0xFF161616)
                    : const Color(0xFF15151E)))
        : const Color(0xFFFFFFFF);
    final sliderInactive = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.black.withValues(alpha: 0.14);

    const fontFamily = 'Inter';
    final baseTextTheme = isDark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;
    final textTheme = baseTextTheme.apply(fontFamily: fontFamily);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: compactDensity
          ? VisualDensity.compact
          : VisualDensity.standard,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: scaffoldBg,
      extensions: [ext],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 50,
        centerTitle: false,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: colorScheme.onSurface,
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) =>
            const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
        height: 56,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.16),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      tabBarTheme: TabBarThemeData(
        dividerHeight: 0,
        indicatorSize: TabBarIndicatorSize.label,
        indicatorColor: colorScheme.primary,
        labelColor: colorScheme.onSurface,
        unselectedLabelColor: colorScheme.onSurface.withValues(alpha: 0.52),
        labelStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colorScheme.primary,
        inactiveTrackColor: sliderInactive,
        thumbColor: isDark ? Colors.white : colorScheme.primary,
        trackHeight: 3.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: sheetSurface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: sheetSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: sheetSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
    );
  }

  /// Default dark theme helper.
  static ThemeData getTheme() =>
      build(accent: AppAccents.violet, brightness: Brightness.dark);
}
