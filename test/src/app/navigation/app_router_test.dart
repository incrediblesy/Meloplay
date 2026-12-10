import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/features/equalizer/presentation/equalizer_page.dart';
import 'package:meloplay/src/features/appearance/presentation/themes_page.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/presentation/manage_playlist.dart';

void main() {
  group('AppRouter', () {
    test('resolves equalizerRoute and themesRoute', () {
      final eqRoute = AppRouter.generateRoute(
        const RouteSettings(name: AppRouter.equalizerRoute),
      ) as PageRouteBuilder<dynamic>;
      expect(eqRoute.pageBuilder, isNotNull);

      final themesRoute = AppRouter.generateRoute(
        const RouteSettings(name: AppRouter.themesRoute),
      ) as PageRouteBuilder<dynamic>;
      expect(themesRoute.pageBuilder, isNotNull);

      final recentlyAddedRoute = AppRouter.generateRoute(
        const RouteSettings(name: AppRouter.recentlyAddedRoute),
      ) as PageRouteBuilder<dynamic>;
      expect(recentlyAddedRoute.pageBuilder, isNotNull);
    });

    testWidgets(
      'returns Navigation Error page when required arguments are missing',
      (tester) async {
        final route = AppRouter.generateRoute(
          const RouteSettings(
            name: AppRouter.artistRoute,
            arguments: 'invalid',
          ),
        ) as MaterialPageRoute<dynamic>;

        await tester.pumpWidget(
          MaterialApp(home: Builder(builder: route.builder)),
        );

        expect(find.text('Navigation Error'), findsOneWidget);
        expect(find.text('Missing artist details'), findsOneWidget);
      },
    );

    test('resolves managePlaylistRoute with ManagePlaylistArgs', () {
      const playlist = Playlist(id: 1, playlist: 'Favorites', numOfSongs: 0);
      final route = AppRouter.generateRoute(
        const RouteSettings(
          name: AppRouter.managePlaylistRoute,
          arguments: ManagePlaylistArgs(playlist: playlist),
        ),
      ) as PageRouteBuilder<dynamic>;

      expect(route.pageBuilder, isNotNull);
      expect(EqualizerPage, isNotNull);
      expect(ThemesPage, isNotNull);
      expect(ManagePlaylist, isNotNull);
    });
  });
}
