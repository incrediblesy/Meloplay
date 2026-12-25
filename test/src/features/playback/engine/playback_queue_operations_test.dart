import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playback/engine/playback_queue_operations.dart';

void main() {
  test(
    'a failed mutation releases the next mutation in submission order',
    () async {
      final operations = PlaybackQueueOperations();
      final started = Completer<void>();
      final release = Completer<void>();
      final calls = <String>[];
      final first = operations.run<void>(() async {
        calls.add('first');
        started.complete();
        await release.future;
        throw StateError('engine rejected mutation');
      });
      final failure = expectLater(first, throwsStateError);
      final second = operations.run<int>(() async {
        calls.add('second');
        return 2;
      });

      await started.future;
      expect(calls, ['first']);
      release.complete();

      await failure;
      expect(await second, 2);
      expect(calls, ['first', 'second']);
    },
  );

  test('re-entrant shared operations run inline and stay exclusive', () async {
    final operations = PlaybackQueueOperations();
    final release = Completer<void>();
    final events = <String>[];
    final outer = operations.run<int>(() async {
      events.add('outer');
      await release.future;
      return operations.run<int>(() async {
        events.add('inner');
        return 1;
      });
    });
    final external = operations.run<int>(() async {
      events.add('external');
      return 2;
    });

    await Future<void>.delayed(Duration.zero);
    expect(events, ['outer']);
    release.complete();
    expect(await outer, 1);
    expect(await external, 2);
    expect(events, ['outer', 'inner', 'external']);
  });
}
