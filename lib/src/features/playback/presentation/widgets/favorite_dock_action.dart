import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_dock_action.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

/// Player dock favorite toggle, moved out of the title/artist header so track
/// metadata gets the full available width.
class FavoriteDockAction extends StatelessWidget {
  const FavoriteDockAction({
    super.key,
    required this.mediaItemId,
    this.filled = true,
  });

  final String mediaItemId;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SongBloc>();
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<Set<String>>(
      stream: provider.favoritesStream,
      builder: (context, snapshot) {
        final isFavorite =
            snapshot.data?.contains(mediaItemId) ??
            provider.isFavorite(mediaItemId);
        return PlayerDockAction(
          icon: isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          label: l10n.tr('favorites'),
          tooltip: l10n.tr(isFavorite ? 'unfavoriteTrack' : 'favoriteTrack'),
          isActive: isFavorite,
          filled: filled,
          iconOnly: true,
          onTap: () {
            HapticFeedback.lightImpact();
            context.read<SongBloc>().add(ToggleFavorite(mediaItemId));
          },
        );
      },
    );
  }
}
