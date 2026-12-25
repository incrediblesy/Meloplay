import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/playback/engine/playback_constants.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/constants/artwork_sizes.dart';

/// Bridges [AudioPlayer] playback state and media controls with [AudioService]
/// for Android notification and lock-screen controls.
class MeloplayAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static const MethodChannel _widgetChannel = MethodChannel(
    'com.sy.meloplay/widget',
  );

  final AudioPlayer _player;
  final Future<void> Function()? onPlay;
  final Future<void> Function()? onPause;
  final Future<void> Function()? onStop;
  final Future<void> Function(Duration position, {int? index})? onSeek;
  final Future<void> Function()? onSkipToNext;
  final Future<void> Function()? onSkipToPrevious;
  final Future<void> Function(String songId)? onToggleFavorite;
  final bool Function(String songId)? isFavorite;
  final Future<void> Function(LoopMode mode)? onSetLoopMode;
  final Future<void> Function(bool enabled)? onSetShuffleMode;
  final String Function(String key)? translate;
  static const int _maxCachedNotifArtFiles = 20;
  String? _lastWidgetFingerprint;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _shuffleSub;
  StreamSubscription<LoopMode>? _loopSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<Duration?>? _durationSub;

  MeloplayAudioHandler(
    this._player, {
    this.onPlay,
    this.onPause,
    this.onStop,
    this.onSeek,
    this.onSkipToNext,
    this.onSkipToPrevious,
    this.onToggleFavorite,
    this.isFavorite,
    this.onSetLoopMode,
    this.onSetShuffleMode,
    this.translate,
  }) {
    _playbackEventSub = _player.playbackEventStream.listen(_broadcastState);
    _playingSub = _player.playingStream.listen((_) {
      _broadcastState(_player.playbackEvent);
      _syncHomeWidget();
    });
    _shuffleSub = _player.shuffleModeEnabledStream.listen(
      (_) => _broadcastState(_player.playbackEvent),
    );
    _loopSub = _player.loopModeStream.listen(
      (_) => _broadcastState(_player.playbackEvent),
    );
    _currentIndexSub = _player.currentIndexStream.listen(
      _updateCurrentMediaItem,
    );
    _durationSub = _player.durationStream.listen(_syncMediaItemDuration);
  }

  void _syncMediaItemDuration(Duration? resolvedDuration) {
    if (resolvedDuration == null || resolvedDuration <= Duration.zero) return;
    final current = mediaItem.value;
    final playerItem = _player.sequenceState.currentSource?.tag;
    if (playerItem is MediaItem &&
        current != null &&
        playerItem.id != current.id) {
      return;
    }
    if (current != null && current.duration != resolvedDuration) {
      mediaItem.add(current.copyWith(duration: resolvedDuration));
    }
  }

  void updateQueueItems(List<MediaItem> items, {int? currentIndex}) {
    queue.add(List.unmodifiable(items));
    _updateCurrentMediaItem(currentIndex ?? _player.currentIndex);
  }

  void refreshPlaybackState() => _broadcastState(_player.playbackEvent);

  void _updateCurrentMediaItem(int? index) {
    final currentQueue = queue.value;
    if (index != null && index >= 0 && index < currentQueue.length) {
      var item = currentQueue[index];
      final songId = int.tryParse(item.id);
      var hasCachedArt = item.artUri != null && item.artUri!.scheme == 'file';
      if (!hasCachedArt && songId != null && songId > 0) {
        final cached = File(
          '${Directory.systemTemp.path}/meloplay_notif_art_$songId.jpg',
        );
        if (cached.existsSync()) {
          item = item.copyWith(artUri: Uri.file(cached.path));
          hasCachedArt = true;
        }
      }
      mediaItem.add(item);
      _broadcastState(_player.playbackEvent);
      if (hasCachedArt) {
        _syncHomeWidget();
      } else {
        unawaited(_resolveNotificationArtUri(item));
      }
    } else {
      mediaItem.add(null);
      _broadcastState(_player.playbackEvent);
      _syncHomeWidget();
    }
  }

  void _syncHomeWidget() {
    final item = mediaItem.value;
    final hasMedia = item != null;
    final title = item?.title ?? 'Meloplay';
    final artist = item?.artist ?? '';
    final isPlaying = _player.playing;
    final artUri = item?.artUri;
    final artPath = artUri != null && artUri.scheme == 'file'
        ? artUri.toFilePath()
        : null;
    final fingerprint = '$hasMedia|$title|$artist|$isPlaying|$artPath';
    if (fingerprint == _lastWidgetFingerprint) return;
    _lastWidgetFingerprint = fingerprint;
    unawaited(
      _widgetChannel
          .invokeMethod<void>('updateWidget', {
            'title': title,
            'artist': artist,
            'isPlaying': isPlaying,
            'artPath': artPath,
            'hasMedia': hasMedia,
          })
          .catchError((_) {}),
    );
  }

  Future<void> _resolveNotificationArtUri(MediaItem item) async {
    final songId = int.tryParse(item.id);
    if (songId == null || songId <= 0) {
      _syncHomeWidget();
      return;
    }

    try {
      final file = File(
        '${Directory.systemTemp.path}/meloplay_notif_art_$songId.jpg',
      );
      if (!await file.exists()) {
        final bytes = await ArtworkMemoryCache.load(
          id: songId,
          type: ArtworkKind.audio,
          size: ArtworkSizes.notificationArt,
        );
        if (bytes != null && bytes.isNotEmpty) {
          await file.writeAsBytes(bytes, flush: true);
          unawaited(_pruneNotificationArtCache(keepFilePath: file.path));
        }
      }
      final current = mediaItem.value;
      if (current != null && current.id == item.id && await file.exists()) {
        mediaItem.add(current.copyWith(artUri: Uri.file(file.path)));
      }
    } catch (_) {
      // Ignore artwork temp-file errors in background notification updates.
    } finally {
      _syncHomeWidget();
    }
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing;
    final currentIndex = _player.currentIndex;
    final currentId = mediaItem.value?.id;
    final liked = currentId != null && (isFavorite?.call(currentId) ?? false);
    final shuffled = _player.shuffleModeEnabled;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.custom(
            androidIcon: shuffled
                ? 'drawable/ic_shuffle_on'
                : 'drawable/ic_shuffle_off',
            label:
                translate?.call(shuffled ? 'shuffleOn' : 'shuffleOff') ??
                (shuffled ? 'Shuffle On' : 'Shuffle Off'),
            name: 'toggle_shuffle',
          ),
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.custom(
            androidIcon: liked
                ? 'drawable/ic_favorite'
                : 'drawable/ic_favorite_border',
            label:
                translate?.call(liked ? 'unlike' : 'like') ??
                (liked ? 'Unlike' : 'Like'),
            name: 'toggle_favorite',
          ),
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: currentIndex,
        repeatMode: _mapLoopMode(_player.loopMode),
        shuffleMode: _player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  AudioProcessingState _mapProcessingState(ProcessingState state) {
    switch (state) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  AudioServiceRepeatMode _mapLoopMode(LoopMode mode) {
    switch (mode) {
      case LoopMode.off:
        return AudioServiceRepeatMode.none;
      case LoopMode.one:
        return AudioServiceRepeatMode.one;
      case LoopMode.all:
        return AudioServiceRepeatMode.all;
    }
  }

  Future<void> _pruneNotificationArtCache({
    required String keepFilePath,
  }) async {
    try {
      final entries = Directory.systemTemp
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('meloplay_notif_art_'))
          .toList();
      if (entries.length <= _maxCachedNotifArtFiles) return;
      entries.sort(
        (a, b) => a.statSync().modified.compareTo(b.statSync().modified),
      );
      final toDelete = entries.length - _maxCachedNotifArtFiles;
      var deleted = 0;
      for (final file in entries) {
        if (deleted >= toDelete) break;
        if (file.path == keepFilePath) continue;
        try {
          await file.delete();
          deleted++;
        } catch (error, stack) {
          unawaited(
            ErrorLogger.instance.recordError(
              error,
              stack,
              context: 'NotificationArtCleanup',
            ),
          );
        }
      }
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'NotificationArtPrune',
        ),
      );
    }
  }

  @override
  Future<void> play() async {
    if (onPlay != null) {
      await onPlay!();
      return;
    }
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => onPause != null ? onPause!() : _player.pause();

  @override
  Future<void> stop() async {
    if (onStop != null) {
      await onStop!();
    } else {
      await _player.pause();
    }
    return super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!_player.playing) {
      await stop();
    }
  }

  @override
  Future<void> seek(Duration position) =>
      onSeek != null ? onSeek!(position) : _player.seek(position);

  @override
  Future<void> skipToNext() =>
      onSkipToNext != null ? onSkipToNext!() : _player.seekToNext();

  @override
  Future<void> skipToPrevious() {
    if (onSkipToPrevious != null) return onSkipToPrevious!();
    if (_player.position > PlaybackConstants.previousRestartThreshold) {
      return _player.seek(Duration.zero);
    }
    return _player.seekToPrevious();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= queue.value.length) return;
    if (onSeek != null && onPlay != null) {
      await onSeek!(Duration.zero, index: index);
      await onPlay!();
      return;
    }
    await _player.seek(Duration.zero, index: index);
    unawaited(_player.play());
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final loopMode = switch (repeatMode) {
      AudioServiceRepeatMode.none => LoopMode.off,
      AudioServiceRepeatMode.one => LoopMode.one,
      AudioServiceRepeatMode.all ||
      AudioServiceRepeatMode.group => LoopMode.all,
    };
    if (onSetLoopMode != null) {
      await onSetLoopMode!(loopMode);
    } else {
      await _player.setLoopMode(loopMode);
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode != AudioServiceShuffleMode.none;
    if (onSetShuffleMode != null) {
      await onSetShuffleMode!(enabled);
    } else {
      await _player.setShuffleModeEnabled(enabled);
    }
  }

  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'toggle_favorite') {
      final id = mediaItem.value?.id;
      if (id != null && onToggleFavorite != null) {
        await onToggleFavorite!(id);
        _broadcastState(_player.playbackEvent);
      }
    } else if (name == 'toggle_shuffle') {
      final next = !_player.shuffleModeEnabled;
      if (onSetShuffleMode != null) {
        await onSetShuffleMode!(next);
      } else {
        await _player.setShuffleModeEnabled(next);
      }
      _broadcastState(_player.playbackEvent);
    }
  }

  Future<void> disposeHandler() async {
    try {
      await Future.wait(
        <Future<void>?>[
          _playbackEventSub?.cancel(),
          _playingSub?.cancel(),
          _shuffleSub?.cancel(),
          _loopSub?.cancel(),
          _currentIndexSub?.cancel(),
          _durationSub?.cancel(),
        ].whereType<Future<void>>(),
      );
    } finally {
      // Mark the media session idle without routing another stop through player
      // callbacks after the final accounting drain.
      await super.stop();
    }
  }
}
