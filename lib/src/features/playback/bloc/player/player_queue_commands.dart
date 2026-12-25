import 'dart:async';

import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playback/engine/audio_source_mapper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/playback/engine/playback_queue_operations.dart';

class QueueBatchResult {
  const QueueBatchResult({required this.succeeded, required this.failed});

  final int succeeded;
  final int failed;
}

/// Serializes user-facing queue batches and validates undo against the live queue.
class PlayerQueueCommands {
  PlayerQueueCommands(this._player, {PlaybackQueueOperations? operations})
    : _operations = operations ?? PlaybackQueueOperations();

  final MusicPlayer _player;
  final PlaybackQueueOperations _operations;

  Future<void> clear() => _operations.run(_player.clearQueue);

  Future<void> addToQueue(SongModel song) =>
      _operations.run(() => _player.addToQueue(song));

  Future<void> addToQueueNext(SongModel song) =>
      _operations.run(() => _player.addToQueueNext(song));

  Future<void> removeFromQueue(int index) =>
      _operations.run(() => _player.removeFromQueue(index));

  Future<void> removeSongById(int songId) =>
      _operations.run(() => _player.removeSongById(songId));

  Future<void> moveInQueue(int oldIndex, int newIndex) =>
      _operations.run(() => _player.moveInQueue(oldIndex, newIndex));

  Future<QueueBatchResult> enqueueSongs(
    List<SongModel> songs, {
    required bool next,
  }) => _operations.run(() async {
    var succeeded = 0;
    var failed = 0;
    for (final song in next ? songs.reversed : songs) {
      if (AudioSourceMapper.sourceFor(song) == null) {
        failed++;
        continue;
      }
      try {
        if (next) {
          await _player.addToQueueNext(song);
        } else {
          await _player.addToQueue(song);
        }
        succeeded++;
      } catch (_) {
        failed++;
      }
    }
    return QueueBatchResult(succeeded: succeeded, failed: failed);
  });

  Future<void> removeQueueOccurrence(int index) =>
      _operations.run(() => _player.removeFromQueue(index));

  Future<void> restoreQueueOccurrence({
    required SongModel song,
    required int originalIndex,
    required List<SongModel> expectedQueue,
  }) => _operations.run(() async {
    final actual = _player.queue;
    if (!_sameQueue(actual, expectedQueue) ||
        actual.any((entry) => entry.id == song.id)) {
      throw StateError(
        'Queue changed; the removed occurrence cannot be restored safely.',
      );
    }
    await _player.addToQueue(song);
    final appendedIndex = _player.queue.length - 1;
    final destination = originalIndex.clamp(0, _player.queue.length - 1);
    if (appendedIndex != destination) {
      await _player.moveInQueue(appendedIndex, destination);
    }
  });

  bool _sameQueue(List<SongModel> first, List<SongModel> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index].id != second[index].id) return false;
    }
    return true;
  }
}
