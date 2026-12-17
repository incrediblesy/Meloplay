import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/lyrics/presentation/widgets/synced_lyrics_panel.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class _LyricsPlayerBloc extends Bloc<PlayerEvent, PlayerState>
    implements PlayerBloc {
  _LyricsPlayerBloc() : super(const PlayerState());

  final seeks = <PlayerSeek>[];

  @override
  void add(PlayerEvent event) {
    if (event is PlayerSeek) seeks.add(event);
  }

  void position(int seconds) =>
      emit(state.copyWith(position: Duration(seconds: seconds)));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('only nearby lyrics build and the newest seek target wins', (
    tester,
  ) async {
    final bloc = _LyricsPlayerBloc();
    addTearDown(bloc.close);
    final lines = List.generate(
      600,
      (index) => LrcLine(
        timestamp: Duration(seconds: index),
        text: index == 1
            ? 'A wrapped lyric line long enough to need a second line'
            : 'Lyric $index',
      ),
    );
    await tester.pumpWidget(
      BlocProvider<PlayerBloc>.value(
        value: bloc,
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                height: 300,
                child: SyncedLyricsPanel(
                  lines: lines,
                  offsetMs: 0,
                  fontScale: 1,
                  centered: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lyric 599', skipOffstage: false), findsNothing);
    final wrapped = find.text(lines[1].text);
    final before = tester.getSize(wrapped);
    bloc.position(1);
    await tester.pumpAndSettle();
    expect(tester.getSize(wrapped), before);
    await tester.tap(wrapped);
    expect(bloc.seeks, [const PlayerSeek(Duration(seconds: 1))]);

    bloc.position(550);
    await tester.pump();
    bloc.position(300);
    await tester.pumpAndSettle();
    final viewport = tester.getRect(find.byType(ListView));
    expect(viewport.contains(tester.getCenter(find.text('Lyric 300'))), isTrue);
    expect(find.text('Lyric 550', skipOffstage: false), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    final manualOffset = position.pixels;
    bloc.position(480);
    await tester.pumpAndSettle();
    expect(position.pixels, manualOffset);
    await tester.tap(find.text('Back to current line'));
    await tester.pumpAndSettle();
    expect(viewport.contains(tester.getCenter(find.text('Lyric 480'))), isTrue);
  });
}
