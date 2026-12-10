import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';

void main() {
  group('StorageMutationCoordinator', () {
    test('independent concurrent callers queue in strict FIFO order', () async {
      final coordinator = StorageMutationCoordinator();
      final events = <String>[];
      final gate1 = Completer<void>();
      final gate2 = Completer<void>();

      final f1 = coordinator.runExclusive(() async {
        events.add('start-1');
        expect(coordinator.isLocked, isTrue);
        expect(coordinator.isInCurrentZone, isTrue);
        await gate1.future;
        events.add('end-1');
        return 1;
      });

      final f2 = coordinator.runExclusive(() async {
        events.add('start-2');
        await gate2.future;
        events.add('end-2');
        return 2;
      });

      final f3 = coordinator.runExclusive(() async {
        events.add('start-3');
        events.add('end-3');
        return 3;
      });

      // Allow f1 to start.
      await Future<void>.delayed(Duration.zero);
      expect(events, ['start-1']);
      expect(coordinator.isLocked, isTrue);

      gate1.complete();
      expect(await f1, 1);

      await Future<void>.delayed(Duration.zero);
      expect(events, ['start-1', 'end-1', 'start-2']);

      gate2.complete();
      expect(await f2, 2);
      expect(await f3, 3);
      expect(events, [
        'start-1',
        'end-1',
        'start-2',
        'end-2',
        'start-3',
        'end-3',
      ]);
      expect(coordinator.isLocked, isFalse);
      expect(coordinator.isInCurrentZone, isFalse);
    });

    test(
      're-entrant call from inside active transaction throws StateError',
      () async {
        final coordinator = StorageMutationCoordinator();

        await expectLater(
          coordinator.runExclusive(() async {
            await Future<void>.delayed(Duration.zero);
            return coordinator.runExclusive(() async => 'nested');
          }),
          throwsStateError,
        );

        // Coordinator must remain usable after a re-entrant error.
        expect(coordinator.isLocked, isFalse);
        final recovered = await coordinator.runExclusive(() async => 'ok');
        expect(recovered, 'ok');
      },
    );

    test('a callback from a completed transaction still queues behind a new transaction', () async {
      final coordinator = StorageMutationCoordinator();
      final callback = Completer<void>();
      final finish = Completer<void>();
      final events = <String>[];
      late Future<void> deferred;
      await coordinator.runExclusive(() async {
        deferred = callback.future.then((_) {
          expect(coordinator.isInCurrentZone, isFalse);
          return coordinator.runExclusive(() async => events.add('deferred'));
        });
      });
      final active = coordinator.runExclusive(() async {
        callback.complete();
        await finish.future;
        events.add('active');
      });
      await Future<void>.delayed(Duration.zero);
      expect(events, isEmpty);
      finish.complete();
      await Future.wait([active, deferred]);
      expect(events, ['active', 'deferred']);
    });

    test('error in one transaction never poisons queued callers', () async {
      final coordinator = StorageMutationCoordinator();
      final gate = Completer<void>();

      final failing = coordinator.runExclusive<int>(() async {
        await gate.future;
        throw Exception('boom');
      });
      final next = coordinator.runExclusive<int>(() async => 42);

      gate.complete();
      await expectLater(failing, throwsException);
      expect(await next, 42);
      expect(coordinator.isLocked, isFalse);
    });
  });
}
