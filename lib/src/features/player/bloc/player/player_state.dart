part of 'player_bloc.dart';

class PlayerState extends Equatable {
  final List<SongModel> playlist;
  final MediaItem? currentSong;
  final int currentIndex;
  final bool isPlaying;
  final bool isShuffleEnabled;
  final LoopMode loopMode;
  final Duration position;
  final Duration duration;
  final double speed;
  final bool skipSilence;
  final bool isLoading;
  final String? errorMessage;

  // sleep timer fields
  final Duration? sleepTimerRemaining;
  final bool isSleepTimerActive;
  final bool sleepAtEndOfTrack;

  const PlayerState({
    this.playlist = const [],
    this.currentSong,
    this.currentIndex = 0,
    this.isPlaying = false,
    this.isShuffleEnabled = false,
    this.loopMode = LoopMode.off,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.skipSilence = false,
    this.isLoading = false,
    this.errorMessage,

    // sleep timer defaults
    this.sleepTimerRemaining,
    this.isSleepTimerActive = false,
    this.sleepAtEndOfTrack = false,
  });

  PlayerState copyWith({
    List<SongModel>? playlist,
    MediaItem? currentSong,
    bool clearCurrentSong = false,
    int? currentIndex,
    bool? isPlaying,
    bool? isShuffleEnabled,
    LoopMode? loopMode,
    Duration? position,
    Duration? duration,
    double? speed,
    bool? skipSilence,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    Duration? sleepTimerRemaining,
    bool clearSleepTimerRemaining = false,
    bool? isSleepTimerActive,
    bool? sleepAtEndOfTrack,
  }) {
    return PlayerState(
      playlist: playlist ?? this.playlist,
      currentSong: clearCurrentSong ? null : (currentSong ?? this.currentSong),
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      loopMode: loopMode ?? this.loopMode,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      skipSilence: skipSilence ?? this.skipSilence,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sleepTimerRemaining: clearSleepTimerRemaining
          ? null
          : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      isSleepTimerActive: isSleepTimerActive ?? this.isSleepTimerActive,
      sleepAtEndOfTrack: sleepAtEndOfTrack ?? this.sleepAtEndOfTrack,
    );
  }

  @override
  List<Object?> get props => [
    playlist,
    currentSong,
    currentIndex,
    isPlaying,
    isShuffleEnabled,
    loopMode,
    position,
    duration,
    speed,
    skipSilence,
    isLoading,
    errorMessage,
    sleepTimerRemaining,
    isSleepTimerActive,
    sleepAtEndOfTrack,
  ];
}
