import 'package:meloplay/src/features/library/presentation/songs/songs_browse_header.dart';
import 'package:meloplay/src/features/library/presentation/songs/songs_view.dart';
import 'package:meloplay/src/features/library/presentation/widgets/alphabet_scrubber.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/app/widgets/layout/song_row_metrics.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/app/widgets/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/app/widgets/player/seek_bar.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/player_page.dart';
import 'package:meloplay/src/features/lyrics/presentation/player_lyrics_view.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_up_next_row.dart';
import 'package:meloplay/src/features/playback/presentation/layouts/player_layout.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/library/presentation/genres/genres_view.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

import '../../../helpers/fake_storage.dart';

import 'package:meloplay/src/core/design_system/theme/app_motion.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';

class _GenreRepository implements LibraryRepository {
  @override
  Future<List<GenreModel>> getGenres() async => [
    GenreModel({'_id': 1, 'name': 'Ambient', 'num_of_songs': 1}),
    GenreModel({
      '_id': 2,
      'name': 'Post-industrial experimental rock',
      'num_of_songs': 2,
    }),
  ];

  @override
  Future<List<SongModel>> getSongsByGenre(int genreId) async => [
    _song(genreId, 'Track'),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlayerBloc extends Bloc<PlayerEvent, PlayerState>
    implements PlayerBloc {
  _FakePlayerBloc(super.initialState);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake bloc that records dispatched events without registering handlers.
class _RecordingPlayerBloc extends Bloc<PlayerEvent, PlayerState>
    implements PlayerBloc {
  _RecordingPlayerBloc(super.initialState);

  final List<PlayerEvent> events = <PlayerEvent>[];

  void update(PlayerState state) => emit(state);

  @override
  void add(PlayerEvent event) {
    events.add(event);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSongBloc extends Bloc<SongEvent, SongState> implements SongBloc {
  _FakeSongBloc() : super(SongInitial());

  @override
  bool isFavorite(String songId) => false;

  @override
  Stream<Set<String>> get favoritesStream => const Stream<Set<String>>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeEqualizerCubit extends Cubit<EqualizerState>
    implements EqualizerCubit {
  _FakeEqualizerCubit() : super(const EqualizerState());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SongModel _song(int id, String title) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist',
  '_data': '/storage/emulated/0/Music/$id.mp3',
  'duration': 180000,
});

void main() {
  testWidgets('alphabet jumps use the wrapped header and actual grid columns', (
    tester,
  ) async {
    final player = _RecordingPlayerBloc(const PlayerState());
    addTearDown(player.close);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;
    for (final (width, descending) in [(320.0, false), (760.0, true)]) {
      tester.view.physicalSize = Size(width, 560);
      final library = LibraryBloc(
        repository: _SortedSongsRepository(descending),
      );
      final scroll = ScrollController();
      addTearDown(library.close);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MultiBlocProvider(
          key: ValueKey(width),
          providers: [
            BlocProvider<PlayerBloc>.value(value: player),
            BlocProvider<LibraryBloc>.value(value: library),
          ],
          child: MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.7)),
              child: child!,
            ),
            home: Scaffold(body: SongsView(scrollController: scroll)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scrubber = tester.widget<AlphabetScrubber>(
        find.byType(AlphabetScrubber),
      );
      expect(scrubber.letters.first, descending ? 'D' : 'A');
      final header = tester.getSize(find.byType(SongsBrowseHeader)).height;
      final tile = tester.getSize(find.byType(SongListTile).first).height;
      final columns = descending ? 2 : 1;
      scrubber.onLetterChanged('C');
      await tester.pump();
      final index = library.state.songs.indexWhere(
        (song) => song.title.startsWith('C'),
      );
      expect(
        scroll.offset,
        closeTo(header + 16 + (index ~/ columns) * tile, 0.1),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Songs toolbar exposes real totals and commands at narrow widths',
    (tester) async {
      final songs = [_song(1, 'One'), _song(2, 'Two')];
      final bloc = _RecordingPlayerBloc(const PlayerState());
      addTearDown(bloc.close);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final (width, scale) in [(390.0, 1.0), (280.0, 2.0)]) {
        tester.view.physicalSize = Size(width, 600);
        await tester.pumpWidget(
          BlocProvider<PlayerBloc>.value(
            value: bloc,
            child: MaterialApp(
              localizationsDelegates: const [AppLocalizations.delegate],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SongsBrowseHeader(
                    songs: songs,
                    sortType: SongSortField.dateAdded.index,
                    sortOrder: SortOrder.descending.index,
                    totalDuration: const Duration(hours: 1, minutes: 12),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('2 songs'), findsOneWidget);
        expect(find.text('1 hr 12 min'), findsOneWidget);
        final play = find.byTooltip('Play All');
        expect(tester.getSize(play).height, greaterThanOrEqualTo(48));
        final before = bloc.events.length;
        await tester.tap(play);
        expect(bloc.events.skip(before), [
          isA<PlayerSetShuffle>(),
          isA<PlayerLoadPlaylist>(),
        ]);
      }
    },
  );

  testWidgets('density metrics fit ordinary and selected song rows', (
    tester,
  ) async {
    final song = _song(1, 'A long track title that uses the metadata width');
    final bloc = _RecordingPlayerBloc(const PlayerState());
    final theme = ThemeBloc(storage: FakeAppStorage());
    addTearDown(bloc.close);
    addTearDown(theme.close);
    for (final density in DensityLevel.values) {
      theme.add(ChangeDensityLevel(density));
      for (final selected in [false, true]) {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<PlayerBloc>.value(value: bloc),
              BlocProvider<ThemeBloc>.value(value: theme),
            ],
            child: MaterialApp(
              localizationsDelegates: const [AppLocalizations.delegate],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (context) => SizedBox(
                      width: 280,
                      height: SongRowMetrics.extent(context),
                      child: SongListTile(
                        song: song,
                        songs: [song],
                        isSelectionMode: selected,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.text(song.title));
        final duration = tester.getRect(find.text('03:00'));
        expect(duration.top, greaterThanOrEqualTo(title.bottom));
      }
    }
  });

  test(
    'Up Next follows queue occurrences and does not guess shuffle order',
    () {
      final first = _song(1, 'First');
      final second = _song(2, 'Second');
      final repeated = _song(1, 'First again');
      final state = PlayerState(
        playlist: [first, second, repeated],
        currentIndex: 2,
        currentSong: const MediaItem(id: '1', title: 'First again'),
      );
      expect(PlayerUpNextRow.preview(state).labelKey, 'noUpcomingTrack');
      expect(
        PlayerUpNextRow.preview(state.copyWith(currentIndex: 0)).title,
        'Second',
      );
      expect(
        PlayerUpNextRow.preview(state.copyWith(loopMode: LoopMode.one)).title,
        'First again',
      );
      expect(
        PlayerUpNextRow.preview(state.copyWith(loopMode: LoopMode.all)).title,
        'First',
      );
      expect(
        PlayerUpNextRow.preview(state.copyWith(isShuffleEnabled: true)).title,
        isNull,
      );
      expect(
        PlayerUpNextRow.preview(state.copyWith(currentIndex: -1)).title,
        isNull,
      );
      expect(
        PlayerUpNextRow.preview(state.copyWith(playlist: [])).labelKey,
        'queueEmpty',
      );
    },
  );

  group('Player & Library UI regression tests', () {
    testWidgets('genres use a typography-led grid without artwork', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bloc = LibraryBloc(repository: _GenreRepository());
      addTearDown(bloc.close);
      await tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: GenresView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final first = find
          .ancestor(of: find.text('Ambient'), matching: find.byType(InkWell))
          .first;
      final second = find
          .ancestor(
            of: find.text('Post-industrial experimental rock'),
            matching: find.byType(InkWell),
          )
          .first;
      expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
      expect(
        tester.getTopLeft(second).dx,
        greaterThan(tester.getTopLeft(first).dx),
      );
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.byType(CachedArtwork), findsNothing);
    });

    testWidgets('SeekBar formats durations >= 1 hour as H:MM:SS', (
      tester,
    ) async {
      final bloc = _FakePlayerBloc(
        const PlayerState(
          position: Duration(hours: 1, minutes: 5, seconds: 9),
          duration: Duration(hours: 1, minutes: 15, seconds: 3),
        ),
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        BlocProvider<PlayerBloc>.value(
          value: bloc,
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: Center(child: SeekBar())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Position appears in both the elapsed label and the scrub preview pill.
      expect(find.text('1:05:09'), findsAtLeastNWidgets(1));
      expect(find.text('1:15:03'), findsOneWidget);
    });

    testWidgets(
      'LibrarySectionBar uses List/Grid view tooltip instead of Sort on toggle button',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: LibrarySectionBar(
                summary: '10 albums',
                sortLabel: 'Name (A–Z)',
                onSort: () {},
                isGridView: true,
                onToggleView: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final iconButton = tester.widget<IconButton>(find.byType(IconButton));
        expect(iconButton.tooltip, 'List view');
      },
    );

    testWidgets('mini-player queue action follows its live preference', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final playerBloc = _FakePlayerBloc(
        const PlayerState(
          currentSong: MediaItem(id: '0', title: 'Test track'),
        ),
      );
      final themeBloc = ThemeBloc(storage: FakeAppStorage());
      final songBloc = _FakeSongBloc();
      final equalizerCubit = _FakeEqualizerCubit();
      addTearDown(playerBloc.close);
      addTearDown(themeBloc.close);
      addTearDown(songBloc.close);
      addTearDown(equalizerCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<PlayerBloc>.value(value: playerBloc),
            BlocProvider<ThemeBloc>.value(value: themeBloc),
            BlocProvider<SongBloc>.value(value: songBloc),
            BlocProvider<EqualizerCubit>.value(value: equalizerCubit),
          ],
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(bottomNavigationBar: PlayerBottomAppBar()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.queue_music_rounded), findsOneWidget);

      themeBloc.add(ToggleMiniPlayerQueue(false));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.queue_music_rounded), findsNothing);

      themeBloc.add(ToggleMiniPlayerQueue(true));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.queue_music_rounded), findsOneWidget);

      tester.view.physicalSize = const Size(320, 800);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.skip_previous_rounded), findsOneWidget);
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
      expect(find.byIcon(Icons.queue_music_rounded), findsNothing);
      semanticsHandle.dispose();
    });

    testWidgets('mini-player remains pure black and shadowless in AMOLED', (
      tester,
    ) async {
      final playerBloc = _FakePlayerBloc(
        const PlayerState(
          currentSong: MediaItem(id: '0', title: 'Test track'),
        ),
      );
      final themeBloc = ThemeBloc(storage: FakeAppStorage());
      final songBloc = _FakeSongBloc();
      final equalizerCubit = _FakeEqualizerCubit();
      addTearDown(playerBloc.close);
      addTearDown(themeBloc.close);
      addTearDown(songBloc.close);
      addTearDown(equalizerCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<PlayerBloc>.value(value: playerBloc),
            BlocProvider<ThemeBloc>.value(value: themeBloc),
            BlocProvider<SongBloc>.value(value: songBloc),
            BlocProvider<EqualizerCubit>.value(value: equalizerCubit),
          ],
          child: MaterialApp(
            theme: AppThemeData.build(
              accent: AppAccents.violet,
              brightness: Brightness.dark,
              amoledBlack: true,
            ),
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(bottomNavigationBar: PlayerBottomAppBar()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.widget<Material>(
        find.byKey(const ValueKey('mini_player_surface')),
      );
      expect(bar.color, const Color(0xFF000000));
      expect(bar.elevation, 0);
    });

    for (final reducedMotion in [false, true]) {
      testWidgets(
        'single player route supports rapid open and dismissal ($reducedMotion)',
        (tester) async {
          final bloc = _RecordingPlayerBloc(
            const PlayerState(
              currentSong: MediaItem(id: '1', title: 'Track'),
            ),
          );
          final songs = _FakeSongBloc();
          final eq = _FakeEqualizerCubit();
          addTearDown(bloc.close);
          addTearDown(songs.close);
          addTearDown(eq.close);
          await tester.pumpWidget(
            MultiBlocProvider(
              providers: [
                BlocProvider<PlayerBloc>.value(value: bloc),
                BlocProvider<SongBloc>.value(value: songs),
                BlocProvider<EqualizerCubit>.value(value: eq),
              ],
              child: MaterialApp(
                routes: {
                  '/queue': (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => showPlayerSheet(context),
                      child: const Text('Return to player'),
                    ),
                  ),
                },
                localizationsDelegates: const [AppLocalizations.delegate],
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: reducedMotion),
                  child: child!,
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () {
                        showPlayerSheet(context);
                        showPlayerSheet(context);
                      },
                      child: const Text('Open'),
                    ),
                  ),
                  bottomNavigationBar: const PlayerBottomAppBar(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open'));
          await tester.pump();
          final page = find.byType(PlayerPage, skipOffstage: false);
          expect(page, findsOneWidget);
          final route =
              ModalRoute.of(tester.element(page))! as TransitionRoute<void>;
          expect(
            route.transitionDuration,
            reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
          );
          expect(
            route.reverseTransitionDuration,
            reducedMotion ? Duration.zero : AppMotion.fast,
          );
          await tester.pumpAndSettle();
          final playQueue = find.descendant(
            of: page,
            matching: find.byTooltip('Play Queue'),
          );
          debugPrint('Page count before queue tap: ${page.evaluate().length}');
          debugPrint('Queue tooltip count: ${playQueue.evaluate().length}');
          await tester.tap(playQueue);
          await tester.pumpAndSettle();
          expect(ModalRoute.isCurrentOf(tester.element(page)), isFalse);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(ModalRoute.isCurrentOf(tester.element(page)), isTrue);
          await tester.tap(playQueue);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Return to player'));
          await tester.pumpAndSettle();
          expect(page, findsOneWidget);
          expect(ModalRoute.isCurrentOf(tester.element(page)), isTrue);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(page, findsNothing);

          await tester.fling(find.text('Track'), const Offset(0, -100), 600);
          await tester.pumpAndSettle();
          expect(page, findsOneWidget);
          await tester.fling(
            find.byTooltip('Close'),
            const Offset(0, 100),
            600,
          );
          await tester.pumpAndSettle();
          expect(page, findsNothing);
          expect(find.text('Open'), findsOneWidget);

          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final dock = find.byType(PlayerUtilityDock);
          await tester.fling(dock, const Offset(0, -100), 600);
          await tester.pumpAndSettle();
          expect(page, findsOneWidget);
          await tester.fling(dock, const Offset(0, 100), 600);
          await tester.pumpAndSettle();
          expect(page, findsNothing);
          expect(bloc.events.whereType<PlayerNext>(), isEmpty);
        },
      );
    }

    testWidgets(
      'mini-player commands, seek and track updates keep its bounds',
      (tester) async {
        final bloc = _RecordingPlayerBloc(
          const PlayerState(
            currentSong: MediaItem(id: '1', title: 'First'),
            duration: Duration(seconds: 100),
          ),
        );
        addTearDown(bloc.close);
        await tester.pumpWidget(
          BlocProvider<PlayerBloc>.value(
            value: bloc,
            child: const MaterialApp(
              localizationsDelegates: [AppLocalizations.delegate],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(bottomNavigationBar: PlayerBottomAppBar()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final bar = find.byKey(const ValueKey('mini_player_surface'));
        final bounds = tester.getRect(bar);
        await tester.tap(find.byTooltip('Play'));
        await tester.tap(find.byTooltip('Previous'));
        await tester.tap(find.byTooltip('Next'));
        await tester.tapAt(tester.getCenter(find.byType(Slider)));
        expect(bloc.events.whereType<PlayerPlay>(), hasLength(1));
        expect(bloc.events.whereType<PlayerPrevious>(), hasLength(1));
        expect(bloc.events.whereType<PlayerNext>(), hasLength(1));
        expect(bloc.events.whereType<PlayerSeek>(), hasLength(1));

        bloc.update(
          bloc.state.copyWith(
            currentSong: const MediaItem(id: '2', title: 'Second'),
            isPlaying: true,
          ),
        );
        await tester.pump();
        expect(find.text('First'), findsNothing);
        expect(find.text('Second'), findsOneWidget);
        bloc.update(
          bloc.state.copyWith(
            currentSong: const MediaItem(id: '2', title: 'Edited title'),
          ),
        );
        await tester.pump();
        expect(find.text('Edited title'), findsOneWidget);
        expect(tester.getRect(bar), bounds);
        final coverFinder = find.byKey(const ValueKey(2));
        final cover = tester.widget<CachedArtwork>(coverFinder);
        bloc.update(bloc.state.copyWith(position: const Duration(seconds: 12)));
        await tester.pump();
        expect(tester.widget<CachedArtwork>(coverFinder), same(cover));
        await tester.tap(find.byTooltip('Pause'));
        expect(bloc.events.whereType<PlayerPause>(), hasLength(1));
      },
    );

    testWidgets(
      'all styles share controls in four locales and responsive themes',
      (tester) async {
        final bloc = _RecordingPlayerBloc(
          PlayerState(
            currentSong: const MediaItem(
              id: '1',
              title: 'A track title long enough to overflow on a small device',
              album: 'An album title long enough to overflow on a small device',
              artist: 'A very long artist credit for the new player',
            ),
            playlist: [_song(1, 'Track')],
            duration: const Duration(minutes: 3),
          ),
        );
        final eq = _FakeEqualizerCubit();
        final songs = _FakeSongBloc();
        final theme = ThemeBloc(storage: FakeAppStorage());
        addTearDown(bloc.close);
        addTearDown(eq.close);
        addTearDown(songs.close);
        addTearDown(theme.close);
        tester.view.devicePixelRatio = 1;
        tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 24);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewPadding);
        addTearDown(tester.view.resetPhysicalSize);

        for (final (language, brightness, amoled) in [
          ('en', Brightness.light, false),
          ('ru', Brightness.dark, false),
          ('uz', Brightness.dark, true),
          ('es', Brightness.light, false),
        ]) {
          for (final size in [
            const Size(320, 480),
            const Size(390, 844),
            const Size(280, 420),
            const Size(480, 280),
            const Size(680, 320),
          ]) {
            tester.view.physicalSize = size;
            await tester.pumpWidget(
              MultiBlocProvider(
                providers: [
                  BlocProvider<PlayerBloc>.value(value: bloc),
                  BlocProvider<ThemeBloc>.value(value: theme),
                  BlocProvider<SongBloc>.value(value: songs),
                  BlocProvider<EqualizerCubit>.value(value: eq),
                ],
                child: MaterialApp(
                  locale: Locale(language),
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    AppLocalizations.fallbackCupertinoDelegate,
                  ],
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: AppThemeData.build(
                    accent: AppAccents.violet,
                    brightness: brightness,
                    amoledBlack: amoled,
                    dynamicColorScheme: language == 'es'
                        ? ColorScheme.fromSeed(seedColor: Colors.teal)
                        : null,
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      disableAnimations: true,
                      textScaler: TextScaler.linear(
                        language == 'en' && size.width == 390 ? 1 : 1.7,
                      ),
                      padding: const EdgeInsets.only(bottom: 24),
                    ),
                    child: child!,
                  ),
                  home: PlayerPage(
                    lyricsBuilder: (context, song) =>
                        PlayerLyricsView(song: song),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            for (final style in PlayerStyle.values) {
              theme.add(ChangePlayerStyle(style));
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<PlayerArtworkStage>(find.byType(PlayerArtworkStage))
                    .style,
                style,
              );
              expect(find.byType(SeekBar), findsOneWidget);
              expect(find.byIcon(Icons.skip_previous_rounded), findsOneWidget);
              expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
              expect(find.byIcon(Icons.lyrics_outlined), findsOneWidget);
              final immersiveLayout = tester
                  .widget<PlayerLayout>(find.byType(PlayerLayout))
                  .immersiveArtwork;
              final cover = immersiveLayout
                  ? find.byKey(const ValueKey(1))
                  : find.descendant(
                      of: find.byType(PlayerArtworkStage),
                      matching: find.byType(CachedArtwork),
                    );
              final rect = tester.getRect(cover);
              final seek = tester.getRect(find.byType(SeekBar));
              final transport = tester.getRect(find.byType(PlayerControlsRow));
              if (style == PlayerStyle.minimal) {
                expect(rect.size, const Size.square(72));
                expect(find.byType(PlayerUtilityDock), findsNothing);
                expect(find.byType(PlayerUpNextRow), findsNothing);
                expect(seek.bottom, lessThanOrEqualTo(transport.top));
                if (language == 'en' && size == const Size(390, 844)) {
                  expect(find.text('NOW PLAYING'), findsNothing);
                  expect(find.byTooltip('Queue'), findsOneWidget);
                  expect(find.byTooltip('Add to favorites'), findsOneWidget);
                  final more = find.byTooltip('More');
                  await tester.tap(more);
                  await tester.pumpAndSettle();
                  for (final label in [
                    'Playback options',
                    'Playback Speed',
                    'Equalizer',
                    'Sleep Timer',
                    'Track details',
                    'Player style',
                  ]) {
                    expect(find.text(label), findsOneWidget);
                  }
                  await tester.tap(find.text('Playback Speed'));
                  await tester.pumpAndSettle();
                  expect(find.byType(ChoiceChip), findsWidgets);
                  await tester.binding.handlePopRoute();
                  await tester.pumpAndSettle();
                  await tester.tap(find.byIcon(Icons.lyrics_outlined));
                  await tester.pump(const Duration(milliseconds: 100));
                  expect(find.byType(PlayerLyricsView), findsOneWidget);
                  expect(cover, findsNothing);
                  await tester.tap(find.byIcon(Icons.lyrics_rounded));
                  await tester.pump(const Duration(milliseconds: 100));
                  expect(cover, findsOneWidget);
                }
                bloc.update(bloc.state.copyWith(isPlaying: true));
                await tester.pump();
                expect(tester.getRect(cover), rect);
                bloc.update(bloc.state.copyWith(isPlaying: false));
                await tester.pump();
                continue;
              }
              final dock = tester.getRect(find.byType(PlayerUtilityDock));
              final upNext = tester.getRect(find.byType(PlayerUpNextRow));
              expect(dock.bottom, lessThanOrEqualTo(seek.top));
              expect(seek.bottom, lessThanOrEqualTo(transport.top));
              expect(transport.bottom, lessThan(upNext.top));
              if (size == const Size(390, 844)) {
                if (style == PlayerStyle.classic) {
                  expect(rect.left, greaterThanOrEqualTo(seek.left));
                  expect(rect.center.dx, seek.center.dx);
                  expect(rect.height, rect.width);
                  expect(upNext.bottom, lessThan(size.height - 24));
                } else {
                  expect(upNext.bottom, lessThan(size.height - 24));
                }
              }

              if (immersiveLayout) {
                expect(rect.top, 0);
                expect(
                  tester
                      .getTopLeft(
                        find.byIcon(Icons.keyboard_arrow_down_rounded),
                      )
                      .dy,
                  greaterThanOrEqualTo(48),
                );
                expect(find.byIcon(Icons.lyrics_outlined), findsOneWidget);
                final overlay = tester
                    .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
                      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                    );
                expect(overlay.value.systemNavigationBarColor, isNotNull);
              }
              if (language == 'en' &&
                  (size == const Size(320, 480) ||
                      size == const Size(390, 844))) {
                if (style == PlayerStyle.classic && size.width == 390) {
                  final dock = find.byType(PlayerUtilityDock);
                  expect(find.byTooltip('Add to favorites'), findsOneWidget);
                  expect(
                    find.descendant(
                      of: dock,
                      matching: find.byTooltip('Add to favorites'),
                    ),
                    findsOneWidget,
                  );
                  final favoriteAction = find.descendant(
                    of: dock,
                    matching: find.byTooltip('Add to favorites'),
                  );
                  expect(favoriteAction, findsOneWidget);
                  expect(
                    tester.getSize(favoriteAction).width,
                    greaterThanOrEqualTo(48),
                  );
                  expect(tester.getRect(dock).left, 0);
                  await tester.drag(dock, const Offset(-300, 0));
                  await tester.pumpAndSettle();
                  final scrollable = tester.state<ScrollableState>(
                    find.descendant(
                      of: dock,
                      matching: find.byType(Scrollable),
                    ),
                  );
                  expect(scrollable.position.pixels, greaterThan(0));
                  expect(bloc.events.whereType<PlayerNext>(), isEmpty);
                }
                await tester.ensureVisible(find.byIcon(Icons.lyrics_outlined));
                final dockTop = tester
                    .getTopLeft(find.byType(PlayerUtilityDock))
                    .dy;
                final seekTop = tester.getTopLeft(find.byType(SeekBar)).dy;
                final controlsTop = tester
                    .getTopLeft(find.byType(PlayerControlsRow))
                    .dy;
                final artworkRect = tester.getRect(
                  find.byType(PlayerArtworkStage),
                );

                await tester.tap(find.byIcon(Icons.lyrics_outlined));
                await tester.pump(const Duration(milliseconds: 100));
                expect(find.byType(PlayerLyricsView), findsOneWidget);
                expect(cover, findsNothing);
                expect(
                  tester.getTopLeft(find.byType(PlayerUtilityDock)).dy,
                  dockTop,
                );
                expect(tester.getTopLeft(find.byType(SeekBar)).dy, seekTop);
                expect(
                  tester.getTopLeft(find.byType(PlayerControlsRow)).dy,
                  controlsTop,
                );
                expect(
                  tester.getRect(find.byType(PlayerArtworkStage)),
                  artworkRect,
                );
                expect(find.byIcon(Icons.lyrics_rounded), findsOneWidget);
                await tester.tap(find.byIcon(Icons.lyrics_rounded));
                await tester.pump(const Duration(milliseconds: 100));
              }
              bloc.update(bloc.state.copyWith(isPlaying: true));
              await tester.pump();
              expect(tester.getRect(cover), rect);
              if (style == PlayerStyle.vinyl) {
                final rotation = tester.widget<RotationTransition>(
                  find.descendant(
                    of: find.byType(PlayerArtworkStage),
                    matching: find.byType(RotationTransition),
                  ),
                );
                expect(rotation.turns.isAnimating, isFalse);
              }
              bloc.update(bloc.state.copyWith(isPlaying: false));
              await tester.pump();
            }
          }
        }
      },
    );

    testWidgets('horizontal skip is scoped to the artwork stage', (
      tester,
    ) async {
      final bloc = _RecordingPlayerBloc(
        const PlayerState(
          currentSong: MediaItem(id: '1', title: 'Artwork Swipe'),
        ),
      );
      addTearDown(bloc.close);
      final song = _song(1, 'Artwork Swipe');
      const mediaItem = MediaItem(id: '1', title: 'Artwork Swipe');

      await tester.pumpWidget(
        BlocProvider<PlayerBloc>.value(
          value: bloc,
          child: MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  height: 420,
                  child: PlayerArtworkStage(
                    mediaItem: mediaItem,
                    songModel: song,
                    showLyrics: false,
                    isLandscape: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.drag(find.byType(PlayerArtworkStage), const Offset(-120, 0));
      await tester.pumpAndSettle();

      expect(bloc.events.whereType<PlayerNext>(), isNotEmpty);
    });

    testWidgets('title and artist stay tightly spaced with favorite in dock', (
      tester,
    ) async {
      final songBloc = _FakeSongBloc();
      addTearDown(songBloc.close);
      final song = _song(7, 'A Track Title');
      await tester.pumpWidget(
        BlocProvider<SongBloc>.value(
          value: songBloc,
          child: MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PlayerTrackHeader(
                mediaItem: const MediaItem(id: '7', title: 'A Track Title'),
                songModel: song,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final titleRect = tester.getRect(find.text('A Track Title'));
      final artistRect = tester.getRect(find.text('Artist'));
      expect(artistRect.top - titleRect.bottom, lessThanOrEqualTo(4));
      expect(find.byTooltip('Add to favorites'), findsNothing);
    });
  });
}

class _SortedSongsRepository extends _GenreRepository {
  _SortedSongsRepository(this.descending);

  final bool descending;

  @override
  int get currentSortType => SongSortField.title.index;

  @override
  int get currentOrderType =>
      descending ? SortOrder.descending.index : SortOrder.ascending.index;

  @override
  Future<List<SongModel>> getSongs() async {
    final songs = [
      for (final (group, letter) in ['A', 'B', 'C', 'D'].indexed)
        for (var index = 0; index < 10; index++)
          _song(group * 10 + index + 1, '$letter track $index'),
    ];
    return descending ? songs.reversed.toList() : songs;
  }
}
