import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/layout/marquee_text.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';

class ListeningInsightsCard extends StatelessWidget {
  const ListeningInsightsCard({
    super.key,
    required this.songs,
    required this.playCounts,
    required this.totalPlays,
  });

  final List<SongModel> songs;
  final Map<String, int> playCounts;
  final int totalPlays;

  int _weightFor(SongModel song) => playCounts[song.id.toString()] ?? 1;

  String _mostPlayedValue(
    String? Function(SongModel song) selector,
    String fallback,
  ) {
    final counts = <String, int>{};
    for (final song in songs) {
      final v = selector(song)?.trim();
      if (v == null || v.isEmpty || v == '<unknown>') continue;
      counts[v] = (counts[v] ?? 0) + _weightFor(song);
    }
    if (counts.isEmpty) return fallback;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  String _formatTotalDuration() {
    final totalMs = songs.fold<int>(
      0,
      (sum, s) => sum + ((s.duration ?? 0) * _weightFor(s)),
    );
    final dur = Duration(milliseconds: totalMs);
    final h = dur.inHours;
    final m = dur.inMinutes.remainder(60);
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final unknownLabel = l10n.tr('unknown');
    final topArtist = _mostPlayedValue((s) => s.artist, unknownLabel);
    final topAlbum = _mostPlayedValue((s) => s.album, unknownLabel);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppRadius.card),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _InsightMetric(
                  icon: Icons.play_circle_outline_rounded,
                  label: l10n.tr('totalPlays'),
                  value: '$totalPlays',
                ),
                const SizedBox(width: AppSpacing.smMd),
                _InsightMetric(
                  icon: Icons.schedule_rounded,
                  label: l10n.tr('listeningTime'),
                  value: _formatTotalDuration(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.smMd),
            Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(
                alpha: isDark ? 0.16 : 0.3,
              ),
            ),
            const SizedBox(height: 10),
            _InsightRow(
              icon: Icons.person_outline_rounded,
              label: l10n.tr('topArtist'),
              value: topArtist,
            ),
            const SizedBox(height: AppSpacing.sm),
            _InsightRow(
              icon: Icons.album_outlined,
              label: l10n.tr('topAlbum'),
              value: topAlbum,
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: colorScheme.primary),
        const SizedBox(width: 6),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: MarqueeText(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
