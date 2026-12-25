import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class AnimatedFavoriteButton extends StatelessWidget {
  const AnimatedFavoriteButton({
    super.key,
    required this.isFavorite,
    required this.mediaItem,
  });

  final bool isFavorite;
  final MediaItem mediaItem;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      selected: isFavorite,
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        tooltip: l10n.tr(isFavorite ? 'unfavoriteTrack' : 'favoriteTrack'),
        onPressed: () {
          HapticFeedback.lightImpact();
          context.read<SongBloc>().add(ToggleFavorite(mediaItem.id));
        },
        icon: AnimatedSwitcher(
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 100),
          ),
          child: Icon(
            isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(isFavorite),
            color: isFavorite ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
