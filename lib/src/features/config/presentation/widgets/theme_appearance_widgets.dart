import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/app_icon_service.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class ThemeLivePreviewCard extends StatelessWidget {
  const ThemeLivePreviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    PlayerState? playerState;
    try {
      playerState = context.watch<PlayerBloc>().state;
    } catch (_) {}

    final l10n = AppLocalizations.of(context);
    final currentSong = playerState?.currentSong;
    final songId = currentSong != null ? int.tryParse(currentSong.id) : null;
    final title = currentSong?.title ?? l10n.tr('previewTrackTitle');
    final artist = currentSong?.artist ?? l10n.tr('previewTrackArtist');
    final isPlaying = playerState?.isPlaying ?? false;
    final durationMs = playerState?.duration.inMilliseconds ?? 0;
    final positionMs = playerState?.position.inMilliseconds ?? 0;
    final progress = durationMs > 0
        ? (positionMs / durationMs).clamp(0.0, 1.0)
        : 0.62;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: ThemeColors.miniPlayerSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (songId != null)
                CachedArtwork(
                  id: songId,
                  type: ArtworkKind.audio,
                  size: AppSizing.miniPlayerArtwork,
                  decodeSize: 128,
                  borderRadius: 10,
                )
              else
                Container(
                  width: AppSizing.miniPlayerArtwork,
                  height: AppSizing.miniPlayerArtwork,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.music_note_rounded,
                    color: colorScheme.primary,
                    size: AppSizing.iconMd,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.caption,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary,
                ),
                child: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: AppSizing.iconMd,
                  color: colorScheme.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.xs),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: colorScheme.onSurface.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class ThemeAccentTile extends StatelessWidget {
  const ThemeAccentTile({
    super.key,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  final AppAccent accent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMonochrome = accent == AppAccents.monochrome;
    final swatchHighlight = isMonochrome
        ? (isDark ? Colors.white : Colors.black)
        : accent.seedColor;
    final checkColor = isMonochrome
        ? (isDark ? Colors.black : Colors.white)
        : (accent.seedColor.computeLuminance() > 0.45
              ? Colors.black
              : Colors.white);

    return Material(
      color: isSelected
          ? swatchHighlight.withValues(alpha: isMonochrome ? 0.12 : 0.16)
          : ThemeColors.cardSurface(context),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: isSelected
                  ? swatchHighlight
                  : ThemeColors.borderColor(context),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isMonochrome ? null : accent.seedColor,
                  gradient: isMonochrome
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          stops: [0.5, 0.5],
                          colors: [Colors.white, Color(0xFF18181B)],
                        )
                      : null,
                  border: isMonochrome
                      ? Border.all(
                          color: colorScheme.onSurface.withValues(alpha: 0.25),
                          width: 1,
                        )
                      : null,
                ),
                child: isSelected
                    ? Container(
                        alignment: Alignment.center,
                        decoration: isMonochrome
                            ? BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.92)
                                    : Colors.black.withValues(alpha: 0.88),
                              )
                            : null,
                        child: Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: checkColor,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  accent.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppIconPicker extends StatefulWidget {
  const AppIconPicker({super.key});

  @override
  State<AppIconPicker> createState() => _AppIconPickerState();
}

class _AppIconPickerState extends State<AppIconPicker> {
  AppIconVariant _selected = AppIconVariant.defaultIcon;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCurrent());
  }

  Future<void> _loadCurrent() async {
    final current = await AppIconService.getCurrentIcon();
    if (!mounted) return;
    setState(() => _selected = current);
  }

  Future<void> _select(AppIconVariant variant) async {
    if (variant == _selected) return;
    setState(() => _selected = variant);
    await AppIconService.setIcon(variant);
  }

  static List<Color> _gradientFor(AppIconVariant variant) {
    switch (variant) {
      case AppIconVariant.defaultIcon:
        return const [Color(0xFF4C1D95), Color(0xFF8B5CF6)];
      case AppIconVariant.midnight:
        return const [Color(0xFF050508), Color(0xFF27273D)];
      case AppIconVariant.emerald:
        return const [Color(0xFF064E3B), Color(0xFF10B981)];
      case AppIconVariant.sunset:
        return const [Color(0xFF9F1239), Color(0xFFF97316)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: AppIconVariant.values.map((variant) {
        final isSelected = variant == _selected;
        final colors = _gradientFor(variant);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => unawaited(_select(variant)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: ThemeColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                    color: isSelected
                        ? colorScheme.primary
                        : ThemeColors.borderColor(context),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: AppSizing.miniPlayerArtwork,
                      height: AppSizing.miniPlayerArtwork,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: colors,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.music_note_rounded,
                        color: Colors.white,
                        size: AppSizing.iconLg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      variant.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
