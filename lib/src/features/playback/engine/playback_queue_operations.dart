import 'dart:async';

/// Serializes mutations of the engine queue and its published snapshot.
///
/// Re-entrant calls made from inside an active operation on this instance run
/// immediately so composite operations can safely share one lock.
class PlaybackQueueOperations {
  final Object _zoneToken = Object();
  Future<void> _tail = Future<void>.value();
  Object? _activeOperation;

  bool get _isInCurrentZone =>
      _activeOperation != null &&
      identical(Zone.current[_zoneToken], _activeOperation);

  Future<T> run<T>(Future<T> Function() operation) {
    if (_isInCurrentZone) return operation();

    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    final result = Completer<T>();
    previous.whenComplete(() async {
      final token = Object();
      _activeOperation = token;
      try {
        final value = await runZoned<Future<T>>(
          operation,
          zoneValues: <Object, Object?>{_zoneToken: token},
        );
        result.complete(value);
      } catch (error, stack) {
        result.completeError(error, stack);
      } finally {
        _activeOperation = null;
        if (!done.isCompleted) done.complete();
      }
    });
    return result.future;
  }
}
