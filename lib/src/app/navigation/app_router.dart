import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/features/equalizer/presentation/equalizer_page.dart';
import 'package:meloplay/src/features/appearance/presentation/player_appearance_page.dart';
import 'package:meloplay/src/features/library/presentation/scan/scan_page.dart';
import 'package:meloplay/src/features/settings/presentation/settings_page.dart';
import 'package:meloplay/src/features/appearance/presentation/themes_page.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/library/presentation/albums/album_page.dart';
import 'package:meloplay/src/features/library/presentation/artists/artist_page.dart';
import 'package:meloplay/src/features/library/presentation/folders/folder_page.dart';
import 'package:meloplay/src/features/library/presentation/genres/genre_page.dart';
import 'package:meloplay/src/app/shell/home_page.dart';
import 'package:meloplay/src/features/metadata/presentation/tag_editor_page.dart';
import 'package:meloplay/src/features/search/presentation/search_page.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/features/playback/presentation/queue_page.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/library/presentation/favorites/favorites_page.dart';
import 'package:meloplay/src/features/listening_history/presentation/listening_insights_page.dart';
import 'package:meloplay/src/features/playlists/presentation/manage_playlist.dart';
import 'package:meloplay/src/features/listening_history/presentation/most_played_page.dart';
import 'package:meloplay/src/features/playlists/presentation/playlist_details_page.dart';
import 'package:meloplay/src/features/playlists/presentation/recently_added_page.dart';
import 'package:meloplay/src/features/listening_history/presentation/recents_page.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class ManagePlaylistArgs {
  const ManagePlaylistArgs({required this.playlist});
  final Playlist playlist;
}

class AppRouter {
  static const String homeRoute = '/';
  static const String favoritesRoute = '/favorites';
  static const String recentsRoute = '/recents';
  static const String mostPlayedRoute = '/mostPlayed';
  static const String recentlyAddedRoute = '/recentlyAdded';
  static const String artistRoute = '/artist';
  static const String albumRoute = '/album';
  static const String genreRoute = '/genre';
  static const String folderRoute = '/folder';
  static const String themesRoute = '/themes';
  static const String playerAppearanceRoute = '/playerAppearance';
  static const String settingsRoute = '/settings';
  static const String equalizerRoute = '/equalizer';
  static const String playlistDetailsRoute = '/playlist';
  static const String queueRoute = '/queue';
  static const String searchRoute = '/search';
  static const String scanRoute = '/scan';
  static const String managePlaylistRoute = '/managePlaylist';
  static const String tagEditorRoute = '/tagEditor';
  static const String listeningInsightsRoute = '/listeningInsights';

  static PageRoute<dynamic> _buildRoute(
    WidgetBuilder builder,
    RouteSettings settings,
  ) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: AppMotion.standard,
      reverseTransitionDuration: AppMotion.fast,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return FadeTransition(
          opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
          child: child,
        );
      },
    );
  }

  static Route<dynamic> generateRoute(RouteSettings settings) {
    final args = settings.arguments;

    switch (settings.name) {
      case homeRoute:
        return _buildRoute((_) => const HomePage(), settings);
      case favoritesRoute:
        return _buildRoute((_) => const FavoritesPage(), settings);
      case recentsRoute:
        return _buildRoute((_) => const RecentsPage(), settings);
      case mostPlayedRoute:
        return _buildRoute(
          (_) => MostPlayedPage(
            repository: sl.isRegistered<SongRepository>()
                ? sl<SongRepository>()
                : null,
          ),
          settings,
        );
      case listeningInsightsRoute:
        return _buildRoute(
          (_) => ListeningInsightsPage(
            repository: sl.isRegistered<SongRepository>()
                ? sl<SongRepository>()
                : null,
          ),
          settings,
        );
      case recentlyAddedRoute:
        return _buildRoute(
          (_) => RecentlyAddedPage(
            repository: sl.isRegistered<LibraryRepository>()
                ? sl<LibraryRepository>()
                : null,
          ),
          settings,
        );
      case artistRoute:
        if (args is! ArtistModel) {
          return _errorRoute('navigationError', 'missingArtistDetails');
        }
        return _buildRoute(
          (_) => ArtistPage(
            artist: args,
            repository: sl.isRegistered<LibraryRepository>()
                ? sl<LibraryRepository>()
                : null,
          ),
          settings,
        );
      case albumRoute:
        if (args is! AlbumModel) {
          return _errorRoute('navigationError', 'missingAlbumDetails');
        }
        return _buildRoute(
          (_) => AlbumPage(
            album: args,
            repository: sl.isRegistered<LibraryRepository>()
                ? sl<LibraryRepository>()
                : null,
          ),
          settings,
        );
      case genreRoute:
        if (args is! GenreModel) {
          return _errorRoute('navigationError', 'missingGenreDetails');
        }
        return _buildRoute(
          (_) => GenrePage(
            genre: args,
            repository: sl.isRegistered<LibraryRepository>()
                ? sl<LibraryRepository>()
                : null,
          ),
          settings,
        );
      case folderRoute:
        if (args is! FolderGroup) {
          return _errorRoute('navigationError', 'missingFolderDetails');
        }
        return _buildRoute((_) => FolderPage(folder: args), settings);
      case themesRoute:
        return _buildRoute((_) => const ThemesPage(), settings);
      case playerAppearanceRoute:
        return _buildRoute((_) => const PlayerAppearancePage(), settings);
      case settingsRoute:
        return _buildRoute((_) => const SettingsPage(), settings);
      case equalizerRoute:
        return _buildRoute((_) => const EqualizerPage(), settings);
      case scanRoute:
        return _buildRoute((_) => const ScanPage(), settings);
      case playlistDetailsRoute:
        if (args is! Playlist) {
          return _errorRoute('navigationError', 'missingPlaylistDetails');
        }
        return _buildRoute(
          (_) => PlaylistDetailsPage(playlist: args),
          settings,
        );
      case queueRoute:
        return _buildRoute((_) => const QueuePage(), settings);
      case searchRoute:
        return _buildRoute((_) => const SearchPage(), settings);
      case managePlaylistRoute:
        if (args is ManagePlaylistArgs) {
          return _buildRoute(
            (_) => ManagePlaylist(playlist: args.playlist),
            settings,
          );
        }
        if (args is Map && args['playlist'] is Playlist) {
          return _buildRoute(
            (_) => ManagePlaylist(playlist: args['playlist'] as Playlist),
            settings,
          );
        }
        return _errorRoute('navigationError', 'missingPlaylistForManagement');
      case tagEditorRoute:
        if (args is! SongModel) {
          return _errorRoute('navigationError', 'missingSongForTagEditor');
        }
        return _buildRoute(
          (_) => TagEditorPage(song: args, mediaLibrary: sl<MediaLibrary>()),
          settings,
        );
      default:
        return _errorRoute('routeNotFound', settings.name ?? '');
    }
  }

  static Route<dynamic> _errorRoute(String titleKey, String message) {
    return MaterialPageRoute<dynamic>(
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return ThemedScaffold(
          title: l10n.tr(titleKey),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                titleKey == 'routeNotFound'
                    ? l10n.tr(titleKey, {'route': message})
                    : l10n.tr(message),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      },
    );
  }
}
