import 'dart:async';

import 'package:meloplay/src/core/services/concurrency/exclusive_mutation_runner.dart';

/// Application-scoped FIFO serializer for storage and playlist mutations so
/// background playback accounting, repository writes, playlist mutations, and
/// backup restore / startup recovery never interleave or overwrite each other's
/// snapshots.
///
/// Independent concurrent callers queue in strict FIFO order. True re-entrant
/// calls (invoked synchronously or asynchronously from inside an active
/// transaction on this coordinator) throw [StateError] to prevent self-deadlock.
class StorageMutationCoordinator implements ExclusiveMutationRunner {
  final Object _zoneToken = Object();
  Future<void> _tail = Future<void>.value();
  Object? _activeTransaction;
  bool _recoveryBlocked = false;

  /// Whether an exclusive transaction is currently executing on this
  /// coordinator.
  bool get isLocked => _activeTransaction != null;

  /// Whether the current execution [Zone] is already inside an exclusive
  /// transaction on this coordinator.
  bool get isInCurrentZone =>
      isLocked && identical(Zone.current[_zoneToken], _activeTransaction);

  bool get isRecoveryBlocked => _recoveryBlocked;

  void blockMutationsForRecovery() {
    _recoveryBlocked = true;
  }

  Future<T> runRecovery<T>(Future<T> Function() action) => _enqueue(() async {
    _recoveryBlocked = true;
    final result = await action();
    _recoveryBlocked = false;
    return result;
  }, recovery: true);

  /// Runs [action] exclusively in FIFO order.
  ///
  /// Independent concurrent callers wait for earlier transactions to finish.
  /// Re-entrant calls from inside an active transaction on this coordinator
  /// throw [StateError] to prevent deadlocks.
  @override
  Future<T> runExclusive<T>(Future<T> Function() action) =>
      _enqueue(action, recovery: false);

  Future<T> _enqueue<T>(Future<T> Function() action, {required bool recovery}) {
    if (isInCurrentZone) {
      throw StateError(
        'Re-entrant StorageMutationCoordinator.runExclusive call detected; '
        'use unlocked internal helpers inside a transaction.',
      );
    }
    if (_recoveryBlocked && !recovery) {
      return Future<T>.error(
        StateError('Storage mutations are blocked until recovery succeeds.'),
      );
    }

    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;

    final result = Completer<T>();
    previous.whenComplete(() async {
      final transaction = Object();
      _activeTransaction = transaction;
      try {
        if (_recoveryBlocked && !recovery) {
          throw StateError(
            'Storage mutations are blocked until recovery succeeds.',
          );
        }
        final value = await runZoned<Future<T>>(
          action,
          zoneValues: <Object, Object?>{_zoneToken: transaction},
        );
        result.complete(value);
      } catch (e, st) {
        result.completeError(e, st);
      } finally {
        _activeTransaction = null;
        if (!done.isCompleted) {
          done.complete();
        }
      }
    });

    return result.future;
  }
}
