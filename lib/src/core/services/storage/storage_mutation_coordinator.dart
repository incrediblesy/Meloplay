import 'dart:async';

/// Application-scoped serializer for storage and playlist mutations so
/// background playback accounting, repository writes, and backup restore /
/// startup recovery never interleave or overwrite each other's snapshots.
class StorageMutationCoordinator {
  Future<void> _chain = Future<void>.value();
  bool _inTransaction = false;

  /// Whether an exclusive transaction is currently executing.
  bool get isLocked => _inTransaction;

  /// Runs [action] exclusively in FIFO order.
  ///
  /// Throws [StateError] if called re-entrantly from inside an active
  /// transaction on this coordinator to prevent nested-lock deadlocks.
  Future<T> runExclusive<T>(Future<T> Function() action) {
    if (_inTransaction) {
      throw StateError(
        'Re-entrant StorageMutationCoordinator.runExclusive call detected; '
        'use unlocked internal helpers inside a transaction.',
      );
    }
    final completer = Completer<T>();
    _chain = _chain.then((_) async {
      _inTransaction = true;
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        _inTransaction = false;
      }
    });
    return completer.future;
  }
}
