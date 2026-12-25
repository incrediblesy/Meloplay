import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  @override
  void initState() {
    super.initState();
    context.read<FavoritesBloc>().add(FetchFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocListener<SongBloc, SongState>(
      listener: (context, state) {
        if (state is ToggleFavoriteSuccess || state is DeleteSongSuccess) {
          context.read<FavoritesBloc>().add(FetchFavorites());
        }
      },
      child: BlocBuilder<FavoritesBloc, FavoritesState>(
        builder: (context, state) {
          return SmartCollectionScaffold(
            title: l10n.tr('likedSongs'),
            icon: Icons.favorite_rounded,
            emptyIcon: Icons.favorite_border_rounded,
            accentColor: const Color(0xFFEF4444),
            songs: state is FavoritesLoaded ? state.favoriteSongs : const [],
            isLoading: state is FavoritesLoading,
            errorMessage: state is FavoritesError
                ? l10n.tr(state.message)
                : null,
            emptyTitle: l10n.tr('noLikedSongs'),
            onRefresh: () async {
              context.read<FavoritesBloc>().add(FetchFavorites());
            },
          );
        },
      ),
    );
  }
}
