import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/features/config/presentation/equalizer_page.dart';
import 'package:meloplay/src/features/config/presentation/player_appearance_page.dart';
import 'package:meloplay/src/features/config/presentation/scan_page.dart';
import 'package:meloplay/src/features/config/presentation/settings_page.dart';
import 'package:meloplay/src/features/config/presentation/themes_page.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/features/home/presentation/album_page.dart';
import 'package:meloplay/src/features/home/presentation/artist_page.dart';
import 'package:meloplay/src/features/home/presentation/folder_page.dart';
import 'package:meloplay/src/features/home/presentation/genre_page.dart';
import 'package:meloplay/src/features/home/presentation/home_page.dart';
import 'package:meloplay/src/features/home/presentation/tag_editor_page.dart';
import 'package:meloplay/src/features/search/presentation/search_page.dart';
import 'package:meloplay/src/features/home/presentation/views/folders_view.dart';
import 'package:meloplay/src/features/player/presentation/queue_page.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playlists/presentation/favorites_page.dart';
import 'package:meloplay/src/features/playlists/presentation/listening_insights_page.dart';
import 'package:meloplay/src/features/playlists/presentation/manage_playlist.dart';
import 'package:meloplay/src/features/playlists/presentation/most_played_page.dart';
import 'package:meloplay/src/features/playlists/presentation/playlist_details_page.dart';
import 'package:meloplay/src/features/playlists/presentation/recently_added_page.dart';
import 'package:meloplay/src/features/playlists/presentation/recents_page.dart';
import 'package:meloplay/src/core/media/media_library.dart';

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
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curveTween = CurveTween(curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: animation.drive(curveTween),
          child: SlideTransition(
            position: animation.drive(
              Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).chain(curveTween),
            ),
            child: child,
          ),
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
            repository: sl.isRegistered<HomeRepository>()
                ? sl<HomeRepository>()
                : null,
          ),
          settings,
        );
      case artistRoute:
        if (args is! ArtistModel) {
          return _errorRoute('Missing artist details');
        }
        return _buildRoute(
          (_) => ArtistPage(
            artist: args,
            repository: sl.isRegistered<HomeRepository>()
                ? sl<HomeRepository>()
                : null,
          ),
          settings,
        );
      case albumRoute:
        if (args is! AlbumModel) {
          return _errorRoute('Missing album details');
        }
        return _buildRoute(
          (_) => AlbumPage(
            album: args,
            repository: sl.isRegistered<HomeRepository>()
                ? sl<HomeRepository>()
                : null,
          ),
          settings,
        );
      case genreRoute:
        if (args is! GenreModel) {
          return _errorRoute('Missing genre details');
        }
        return _buildRoute(
          (_) => GenrePage(
            genre: args,
            repository: sl.isRegistered<HomeRepository>()
                ? sl<HomeRepository>()
                : null,
          ),
          settings,
        );
      case folderRoute:
        if (args is! FolderGroup) {
          return _errorRoute('Missing folder details');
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
          return _errorRoute('Missing playlist details');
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
        return _errorRoute('Missing playlist for management');
      case tagEditorRoute:
        if (args is! SongModel) {
          return _errorRoute('Missing song for tag editor');
        }
        return _buildRoute((_) => TagEditorPage(song: args), settings);
      default:
        return _errorRoute('Route not found: ${settings.name}');
    }
  }

  static Route<dynamic> _errorRoute(String message) {
    return MaterialPageRoute<dynamic>(
      builder: (_) => ThemedScaffold(
        title: 'Navigation Error',
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(message, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}
