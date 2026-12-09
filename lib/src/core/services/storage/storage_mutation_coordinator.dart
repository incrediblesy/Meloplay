import 'dart:async';

/// Application-scoped FIFO serializer for storage and playlist mutations so
/// background playback accounting, repository writes, playlist mutations, and
/// backup restore / startup recovery never interleave or overwrite each other's
/// snapshots.
///
/// Independent concurrent callers queue in strict FIFO order. True re-entrant
/// calls (invoked synchronously or asynchronously from inside an active
/// transaction on this coordinator) throw [StateError] to prevent self-deadlock.
class StorageMutationCoordinator {
  final Object _zoneToken = Object();
  Future<void> _tail = Future<void>.value();
  int _activeCount = 0;

  /// Whether an exclusive transaction is currently executing on this
  /// coordinator.
  bool get isLocked => _activeCount > 0;

  /// Whether the current execution [Zone] is already inside an exclusive
  /// transaction on this coordinator.
  bool get isInCurrentZone => Zone.current[_zoneToken] == true;

  /// Runs [action] exclusively in FIFO order.
  ///
  /// Independent concurrent callers wait for earlier transactions to finish.
  /// Re-entrant calls from inside an active transaction on this coordinator
  /// throw [StateError] to prevent deadlocks.
  Future<T> runExclusive<T>(Future<T> Function() action) {
    if (Zone.current[_zoneToken] == true) {
      throw StateError(
        'Re-entrant StorageMutationCoordinator.runExclusive call detected; '
        'use unlocked internal helpers inside a transaction.',
      );
    }

    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;

    final result = Completer<T>();
    previous.whenComplete(() async {
      _activeCount++;
      try {
        final value = await runZoned<Future<T>>(
          action,
          zoneValues: <Object, Object?>{_zoneToken: true},
        );
        result.complete(value);
      } catch (e, st) {
        result.completeError(e, st);
      } finally {
        _activeCount--;
        if (!done.isCompleted) {
          done.complete();
        }
      }
    });

    return result.future;
  }
}
