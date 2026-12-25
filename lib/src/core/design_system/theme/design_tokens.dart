import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';

/// Consistent spacing scale across Meloplay.
class AppSpacing {
  const AppSpacing._();

  static const double hairline = 1;
  static const double hairlinePlus = 1.5;
  static const double xxs = 2;
  static const double xxsPlus = 2.5;
  static const double tiny = 3;
  static const double xs = 4;
  static const double xsSm = 6;
  static const double xsLg = 7;
  static const double sm = 8;
  static const double smLg = 10;
  static const double smMd = 12;
  static const double mdSm = 14;
  static const double viewTop = 12;
  static const double md = 16;
  static const double mdLg = 18;
  static const double lgSm = 20;
  static const double lg = 24;
  static const double lgXl = 28;
  static const double xl = 32;
  static const double xxl = 48;
  static const double xxxl = 52;
  static const double huge = 96;
}

/// Consistent border radius tokens across Meloplay.
class AppRadius {
  const AppRadius._();

  static const double progress = 3;
  static const double xs = 4;
  static const double xsLg = 5;
  static const double chip = 6;
  static const double sm = 8;
  static const double artwork = 10;
  static const double artworkSm = 11;
  static const double md = 12;
  static const double artworkLarge = 12;
  static const double card = 14;
  static const double cardLarge = 15;
  static const double soft = 16;
  static const double sheet = 18;
  static const double lg = 20;
  static const double xl = 24;
  static const double pill = 999;
}

/// Universal compact-modern sizing & typography scale across Meloplay.
class AppSizing {
  const AppSizing._();

  // Interactive control sizes
  static const double buttonCompact = 40;
  static const double buttonRegular = 48;
  static const double buttonLarge = 52;
  static const double touchTarget = 48;

  // Chrome heights
  static const double appBarHeight = 50;
  static const double tabBarHeight = 40;
  static const double navBarHeight = 56;
  static const double navBarHeightCompact = 48;

  // Artwork & icon badges
  static const double miniPlayerArtwork = 40;
  static const double listTileArtwork = 46;
  static const double listTileExtent = 66;
  static const double songListExtent = 68;
  static const double bottomBarClearance = 100;
  static const double miniPlayerContentExtent = 68;
  static const double iconSm = 18;
  static const double iconMd = 20;
  static const double iconLg = 22;

  // Typography scale
  static const double screenTitle = 22;
  static const double appBarTitle = 19;
  static const double sectionTitle = 16;
  static const double tileTitle = 14.5;
  static const double tileSubtitle = 12;
  static const double caption = 12;

  // Canonical typography scale.
  static const double font10 = 10;
  static const double font11 = 11;
  static const double font12 = 12;
  static const double font13 = 13;
  static const double font14 = 14;
  static const double font16 = 16;
  static const double font18 = 18;
  static const double font20 = 20;
  static const double font22 = 22;
  static const double font24 = 24;
  static const double font30 = 30;

  // Dense component dimension scale for icons, previews, and indicators.
  static const double size12 = 12;
  static const double size13 = 13;
  static const double size14 = 14;
  static const double size15 = 15;
  static const double size16 = 16;
  static const double size17 = 17;
  static const double size18 = 18;
  static const double size19 = 19;
  static const double size20 = 20;
  static const double size21 = 21;
  static const double size22 = 22;
  static const double size24 = 24;
  static const double size26 = 26;
  static const double size28 = 28;
  static const double size30 = 30;
  static const double size32 = 32;
  static const double size36 = 36;
  static const double size40 = 40;
  static const double size42 = 42;
  static const double size44 = 44;
  static const double size46 = 46;
  static const double size48 = 48;
  static const double size52 = 52;
  static const double size54 = 54;
  static const double size56 = 56;
  static const double size64 = 64;
  static const double size68 = 68;
  static const double size76 = 76;
  static const double size82 = 82;
  static const double size120 = 120;
  static const double size170 = 170;
  static const double size196 = 196;
  static const double size256 = 256;
  static const double size330 = 330;

  // Hairline strokes, text line-heights, and small indicator dimensions.
  static const double strokeHairline = 0.6;
  static const double strokeThin = 1;
  static const double strokeProminent = 1.4;
  static const double strokeMedium = 1.5;
  static const double strokeThick = 2;
  static const double lineHeightTight = 1.2;
  static const double lineHeightCompact = 1.35;
  static const double lineHeightSnug = 1.4;
  static const double lineHeightApp = 1.45;
  static const double lineHeightRelaxed = 1.65;
  static const double accentBarWidth = 3;
  static const double sheetHandleHeight = 3.5;
  static const double barThickness = 4;

  // Circular avatar radii.
  static const double avatarRadiusSm = 14;
  static const double avatarRadiusMd = 15;
  static const double avatarRadiusLg = 18;
  static const double avatarRadiusXl = 20;

  // Responsive grid breakpoints
  static int gridColumns(double maxWidth) => maxWidth >= 900
      ? 4
      : maxWidth >= 600
      ? 3
      : 2;
}

/// Reactive theme extension exposing Meloplay's custom surface, gradient,
/// and semantic tokens across Light, Dark, and AMOLED True Black modes.
@immutable
class MeloplayThemeExtension extends ThemeExtension<MeloplayThemeExtension> {
  const MeloplayThemeExtension({
    required this.primaryColor,
    required this.secondaryColor,
    required this.gradient,
    required this.surfaceColor,
    required this.surfaceHoverColor,
    required this.cardSurface,
    required this.miniPlayerSurface,
    required this.navBarSurface,
    required this.borderColor,
    required this.dividerColor,
    required this.iconColor,
    required this.shadowColor,
    required this.overlayColor,
    required this.textColor,
    required this.amoledBlack,
    required this.surfaceSubtle,
    required this.surfaceRaised,
    required this.onSurfaceMuted,
    required this.artworkScrim,
    required this.activeTrackSurface,
    required this.dividerSubtle,
  });

  final Color primaryColor;
  final Color secondaryColor;
  final LinearGradient gradient;
  final Color surfaceColor;
  final Color surfaceHoverColor;
  final Color cardSurface;
  final Color miniPlayerSurface;
  final Color navBarSurface;
  final Color borderColor;
  final Color dividerColor;
  final Color iconColor;
  final Color shadowColor;
  final Color overlayColor;
  final Color textColor;
  final bool amoledBlack;
  final Color surfaceSubtle;
  final Color surfaceRaised;
  final Color onSurfaceMuted;
  final Color artworkScrim;
  final Color activeTrackSurface;
  final Color dividerSubtle;

  factory MeloplayThemeExtension.fromAccent({
    required AppAccent accent,
    required Brightness brightness,
    required ColorScheme colorScheme,
    bool amoledBlack = false,
  }) {
    final isDark = brightness == Brightness.dark;
    final isMonochrome = accent == AppAccents.monochrome;

    if (!isDark) {
      final baseBg = isMonochrome
          ? const Color(0xFFFAFAFA)
          : const Color(0xFFFAFAFC);
      final topTint = isMonochrome
          ? const Color(0xFFF3F3F3)
          : Color.alphaBlend(
              colorScheme.primary.withValues(alpha: 0.08),
              const Color(0xFFF6F7FB),
            );
      return MeloplayThemeExtension(
        primaryColor: baseBg,
        secondaryColor: colorScheme.primary,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.34, 1.0],
          colors: [topTint, baseBg, const Color(0xFFFFFFFF)],
        ),
        surfaceColor: Colors.black.withValues(alpha: 0.035),
        surfaceHoverColor: Colors.black.withValues(alpha: 0.06),
        cardSurface: Colors.black.withValues(alpha: 0.035),
        miniPlayerSurface: isMonochrome
            ? const Color(0xFFF7F7F7)
            : Color.alphaBlend(
                colorScheme.primary.withValues(alpha: 0.04),
                const Color(0xFFFDFDFF),
              ),
        navBarSurface: const Color(0xFFFFFFFF),
        borderColor: Colors.black.withValues(alpha: 0.08),
        dividerColor: Colors.black.withValues(alpha: 0.08),
        iconColor: Colors.black87.withValues(alpha: 0.65),
        shadowColor: Colors.black.withValues(alpha: 0.10),
        overlayColor: colorScheme.primary.withValues(alpha: 0.14),
        textColor: const Color(0xFF14141A),
        amoledBlack: false,
        surfaceSubtle: Colors.black.withValues(alpha: 0.03),
        surfaceRaised: const Color(0xFFFFFFFF),
        onSurfaceMuted: const Color(0xFF14141A).withValues(alpha: 0.66),
        artworkScrim: Colors.black.withValues(alpha: 0.36),
        activeTrackSurface: colorScheme.primary.withValues(alpha: 0.11),
        dividerSubtle: Colors.black.withValues(alpha: 0.06),
      );
    }

    final baseSurface = amoledBlack
        ? const Color(0xFF000000)
        : (isMonochrome ? const Color(0xFF0C0C0C) : const Color(0xFF0B0B10));
    final bottomSurface = amoledBlack
        ? const Color(0xFF000000)
        : (isMonochrome ? const Color(0xFF080808) : const Color(0xFF08080C));
    final topTint = amoledBlack
        ? const Color(0xFF000000)
        : isMonochrome
        ? const Color(0xFF161616)
        : Color.alphaBlend(
            colorScheme.primary.withValues(alpha: 0.16),
            const Color(0xFF101018),
          );
    final elevatedBase = amoledBlack
        ? (isMonochrome ? const Color(0xFF0B0B0B) : const Color(0xFF0A0A0E))
        : (isMonochrome ? const Color(0xFF141414) : const Color(0xFF12121A));

    return MeloplayThemeExtension(
      primaryColor: baseSurface,
      secondaryColor: colorScheme.primary,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.34, 1.0],
        colors: [topTint, baseSurface, bottomSurface],
      ),
      surfaceColor: Colors.white.withValues(alpha: amoledBlack ? 0.045 : 0.05),
      surfaceHoverColor: Colors.white.withValues(alpha: 0.10),
      cardSurface: Colors.white.withValues(alpha: amoledBlack ? 0.045 : 0.05),
      miniPlayerSurface: amoledBlack
          ? const Color(0xFF000000)
          : isMonochrome
          ? elevatedBase
          : Color.alphaBlend(
              colorScheme.primary.withValues(alpha: 0.06),
              elevatedBase,
            ),
      navBarSurface: amoledBlack
          ? const Color(0xFF000000)
          : const Color(0xFF0E0E14),
      borderColor: Colors.white.withValues(alpha: 0.10),
      dividerColor: Colors.white.withValues(alpha: 0.09),
      iconColor: Colors.white.withValues(alpha: 0.72),
      shadowColor: Colors.black.withValues(alpha: 0.45),
      overlayColor: colorScheme.primary.withValues(alpha: 0.16),
      textColor: Colors.white.withValues(alpha: 0.90),
      amoledBlack: amoledBlack,
      surfaceSubtle: Colors.white.withValues(alpha: amoledBlack ? 0.04 : 0.045),
      surfaceRaised: elevatedBase,
      onSurfaceMuted: Colors.white.withValues(alpha: 0.68),
      artworkScrim: Colors.black.withValues(alpha: 0.56),
      activeTrackSurface: colorScheme.primary.withValues(
        alpha: amoledBlack ? 0.14 : 0.16,
      ),
      dividerSubtle: Colors.white.withValues(alpha: 0.065),
    );
  }

  @override
  MeloplayThemeExtension copyWith({
    Color? primaryColor,
    Color? secondaryColor,
    LinearGradient? gradient,
    Color? surfaceColor,
    Color? surfaceHoverColor,
    Color? cardSurface,
    Color? miniPlayerSurface,
    Color? navBarSurface,
    Color? borderColor,
    Color? dividerColor,
    Color? iconColor,
    Color? shadowColor,
    Color? overlayColor,
    Color? textColor,
    bool? amoledBlack,
    Color? surfaceSubtle,
    Color? surfaceRaised,
    Color? onSurfaceMuted,
    Color? artworkScrim,
    Color? activeTrackSurface,
    Color? dividerSubtle,
  }) {
    return MeloplayThemeExtension(
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      gradient: gradient ?? this.gradient,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      surfaceHoverColor: surfaceHoverColor ?? this.surfaceHoverColor,
      cardSurface: cardSurface ?? this.cardSurface,
      miniPlayerSurface: miniPlayerSurface ?? this.miniPlayerSurface,
      navBarSurface: navBarSurface ?? this.navBarSurface,
      borderColor: borderColor ?? this.borderColor,
      dividerColor: dividerColor ?? this.dividerColor,
      iconColor: iconColor ?? this.iconColor,
      shadowColor: shadowColor ?? this.shadowColor,
      overlayColor: overlayColor ?? this.overlayColor,
      textColor: textColor ?? this.textColor,
      amoledBlack: amoledBlack ?? this.amoledBlack,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      onSurfaceMuted: onSurfaceMuted ?? this.onSurfaceMuted,
      artworkScrim: artworkScrim ?? this.artworkScrim,
      activeTrackSurface: activeTrackSurface ?? this.activeTrackSurface,
      dividerSubtle: dividerSubtle ?? this.dividerSubtle,
    );
  }

  @override
  MeloplayThemeExtension lerp(
    covariant ThemeExtension<MeloplayThemeExtension>? other,
    double t,
  ) {
    if (other is! MeloplayThemeExtension) return this;
    return MeloplayThemeExtension(
      primaryColor: Color.lerp(primaryColor, other.primaryColor, t)!,
      secondaryColor: Color.lerp(secondaryColor, other.secondaryColor, t)!,
      gradient: LinearGradient.lerp(gradient, other.gradient, t)!,
      surfaceColor: Color.lerp(surfaceColor, other.surfaceColor, t)!,
      surfaceHoverColor: Color.lerp(
        surfaceHoverColor,
        other.surfaceHoverColor,
        t,
      )!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      miniPlayerSurface: Color.lerp(
        miniPlayerSurface,
        other.miniPlayerSurface,
        t,
      )!,
      navBarSurface: Color.lerp(navBarSurface, other.navBarSurface, t)!,
      borderColor: Color.lerp(borderColor, other.borderColor, t)!,
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      iconColor: Color.lerp(iconColor, other.iconColor, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      overlayColor: Color.lerp(overlayColor, other.overlayColor, t)!,
      textColor: Color.lerp(textColor, other.textColor, t)!,
      amoledBlack: t < 0.5 ? amoledBlack : other.amoledBlack,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      onSurfaceMuted: Color.lerp(onSurfaceMuted, other.onSurfaceMuted, t)!,
      artworkScrim: Color.lerp(artworkScrim, other.artworkScrim, t)!,
      activeTrackSurface: Color.lerp(
        activeTrackSurface,
        other.activeTrackSurface,
        t,
      )!,
      dividerSubtle: Color.lerp(dividerSubtle, other.dividerSubtle, t)!,
    );
  }
}

/// Contrast constants and alpha helpers for content rendered over artwork.
class AppArtworkColors {
  const AppArtworkColors._();

  static const Color foreground = Colors.white;
  static const Color foregroundMuted = Color(0xB3FFFFFF);
  static const Color background = Colors.black;
  static const Color backgroundMuted = Color(0x8A000000);

  static Color highlight(double alpha) => Colors.white.withValues(alpha: alpha);
  static Color scrim(double alpha) => Colors.black.withValues(alpha: alpha);
}
