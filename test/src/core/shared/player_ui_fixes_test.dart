import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/layout/library_section_bar.dart';
import 'package:meloplay/src/core/shared/player/seek_bar.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_up_next_pill.dart';

class _FakePlayerBloc extends Bloc<PlayerEvent, PlayerState>
    implements PlayerBloc {
  _FakePlayerBloc(super.initialState);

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
  group('Player & Library UI regression tests', () {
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
      'PlayerUpNextPill wraps to first song on last track when LoopMode.all',
      (tester) async {
        final playlist = [_song(1, 'Opening Track'), _song(2, 'Closing Track')];
        final bloc = _FakePlayerBloc(
          PlayerState(
            playlist: playlist,
            currentIndex: 1,
            loopMode: LoopMode.all,
            isShuffleEnabled: false,
          ),
        );
        addTearDown(bloc.close);

        await tester.pumpWidget(
          BlocProvider<PlayerBloc>.value(
            value: bloc,
            child: const MaterialApp(
              localizationsDelegates: [AppLocalizations.delegate],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: Center(child: PlayerUpNextPill())),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Opening Track'), findsOneWidget);
      },
    );

    testWidgets(
      'PlayerUpNextPill shows Shuffle instead of sequential track when shuffle is on',
      (tester) async {
        final playlist = [_song(1, 'Track A'), _song(2, 'Track B')];
        final bloc = _FakePlayerBloc(
          PlayerState(
            playlist: playlist,
            currentIndex: 0,
            isShuffleEnabled: true,
          ),
        );
        addTearDown(bloc.close);

        await tester.pumpWidget(
          BlocProvider<PlayerBloc>.value(
            value: bloc,
            child: const MaterialApp(
              localizationsDelegates: [AppLocalizations.delegate],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: Center(child: PlayerUpNextPill())),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Shuffle'), findsOneWidget);
        expect(find.text('Track B'), findsNothing);
      },
    );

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

    testWidgets(
      'InteractivePlayerSheetDrag holds smoothly in the middle without auto-opening',
      (tester) async {
        InteractivePlayerSheetDrag? activeDrag;
        final bloc = _FakePlayerBloc(const PlayerState());
        addTearDown(bloc.close);

        await tester.pumpWidget(
          BlocProvider<PlayerBloc>.value(
            value: bloc,
            child: MaterialApp(
              localizationsDelegates: const [AppLocalizations.delegate],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: Builder(
                    builder: (ctx) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: (d) {
                        final h = MediaQuery.sizeOf(ctx).height;
                        activeDrag ??= InteractivePlayerSheetDrag.start(
                          context: ctx,
                          vsync: tester,
                        );
                        activeDrag!.update(-d.delta.dy / h);
                      },
                      onVerticalDragEnd: (_) {
                        activeDrag?.finish(
                          open: (activeDrag?.progress ?? 0) > 0.32,
                        );
                      },
                      child: const SizedBox(
                        width: 300,
                        height: 60,
                        child: Text('MiniBar'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('MiniBar')),
        );
        // Drag up 300px on a 600px viewport -> 50% and hold!
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -280));
        await tester.pump(const Duration(milliseconds: 500));

        expect(activeDrag, isNotNull);
        expect(activeDrag!.progress, closeTo(0.5, 0.08));

        // Drag back down 180px -> 20% and release (should glide back closed).
        await gesture.moveBy(const Offset(0, 180));
        await tester.pump();
        expect(activeDrag!.progress, closeTo(0.2, 0.08));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(activeDrag!.progress, 0.0);
      },
    );
  });
}
