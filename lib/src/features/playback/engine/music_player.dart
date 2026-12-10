import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

export 'just_audio_player.dart';

abstract class MusicPlayer {
  Future<void> init();
  Future<void> load(MediaItem mediaItem, List<SongModel> playlist);
  MediaItem getMediaItemFromSong(SongModel song);
  Future<void> savePlaylist();
  Future<List<SongModel>> loadPlaylist();
  Future<void> setSequenceFromPlaylist(
    List<SongModel> playlist,
    SongModel lastPlayedSong,
  );
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position, {int? index});
  Future<void> seekToNext();
  Future<void> seekToPrevious();
  Stream<Duration> get position;
  Stream<Duration?> get duration;
  Stream<bool> get shuffleModeEnabled;
  Stream<LoopMode> get loopMode;
  Stream<bool> get playing;
  Stream<int?> get currentIndex;
  Stream<double> get speedStream;
  int? get currentSongIndex;
  MediaItem? get currentMediaItem;
  Duration get currentPosition;
  Duration get currentDuration;
  bool get isPlaying;
  bool get isShuffleEnabled;
  LoopMode get currentLoopMode;
  Stream<SequenceState?> get sequenceState;
  List<SongModel> get playlist;
  Stream<ProcessingState> get processingStateStream;
  Future<void> dispose();
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> setShuffleModeEnabled(bool enabled);
  Future<void> setLoopMode(LoopMode loopMode);
  Future<void> setSkipSilenceEnabled(bool enabled);
  bool isSkipSilenceEnabled();
  ReplayGainMode get replayGainMode;
  Future<void> setReplayGainMode(ReplayGainMode mode);

  // Queue/Playlist management
  Future<void> addToQueue(SongModel song);
  Future<void> addToQueueNext(SongModel song);
  Future<void> removeFromQueue(int index);
  Future<void> removeSongById(int songId);
  Future<void> moveInQueue(int oldIndex, int newIndex);
  Future<void> clearQueue();
  List<SongModel> get queue;
  Stream<List<SongModel>> get queueStream;
  int get queueSize;

  // Equalizer
  Future<bool> isEqualizerEnabled();
  Future<void> setEqualizerEnabled(bool enabled);
  Future<AndroidEqualizerParameters?> getEqualizerParameters();
  Future<void> setEqualizerBandLevel(int bandIndex, double gain);
  Future<void> resetEqualizer();
}
