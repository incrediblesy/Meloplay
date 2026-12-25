part of 'backup_service.dart';

class _CrossDeviceSongMatcher {
  _CrossDeviceSongMatcher(
    List<SongModel> library,
    Map<String, BackupTrack?> tracks,
  ) {
    final byFile = <String, List<BackupTrack>>{};
    final byTags = <(String, String), List<BackupTrack>>{};
    final ids = <BackupTrack, int>{};
    for (final song in library) {
      if (song.id <= 0) continue;
      final track = BackupTrack.fromSong(song);
      ids[track] = song.id;
      if (track.fileName.isNotEmpty) {
        byFile.putIfAbsent(track.fileName, () => []).add(track);
      }
      if (track.title.trim().isNotEmpty) {
        byTags.putIfAbsent(_tags(track), () => []).add(track);
      }
    }

    for (final entry in tracks.entries) {
      final track = entry.value;
      if (track == null) continue;
      final tags = _tags(track);
      final fileMatches = byFile[track.fileName.toLowerCase()] ?? const [];
      final exact = fileMatches.where(
        (candidate) =>
            _tags(candidate) == tags && _sameDuration(track, candidate),
      );
      final tagsOnly = (byTags[tags] ?? const <BackupTrack>[]).where(
        (candidate) => _sameDuration(track, candidate),
      );
      final fileOnly = fileMatches.where((candidate) {
        final candidateTags = _tags(candidate);
        return (tags.$1.isEmpty || tags.$1 == candidateTags.$1) &&
            (tags.$2.isEmpty || tags.$2 == candidateTags.$2) &&
            _sameDuration(track, candidate);
      });
      final match = _unique(exact) ?? _unique(tagsOnly) ?? _unique(fileOnly);
      if (match != null) idsByReference[entry.key] = ids[match]!;
    }
  }

  final idsByReference = <String, int>{};

  static (String, String) _tags(BackupTrack track) =>
      (track.title.trim().toLowerCase(), track.artist.trim().toLowerCase());

  static bool _sameDuration(BackupTrack a, BackupTrack b) {
    final source = a.durationMs;
    final target = b.durationMs;
    return source == null || target == null || (source - target).abs() <= 2000;
  }

  static BackupTrack? _unique(Iterable<BackupTrack> matches) {
    final iterator = matches.iterator;
    if (!iterator.moveNext()) return null;
    final first = iterator.current;
    return iterator.moveNext() ? null : first;
  }

  List<String> remapList(Iterable<String> references) {
    final seen = <String>{};
    final result = <String>[];
    for (final ref in references) {
      if (idsByReference[ref] case final int id) {
        final key = '$id';
        if (seen.add(key)) result.add(key);
      }
    }
    return result;
  }

  Map<String, int> remapCounts(Map<String, int> counts) {
    final result = <String, int>{};
    for (final entry in counts.entries) {
      final id = idsByReference[entry.key];
      if (id == null) continue;
      final key = '$id';
      result[key] = math.max(result[key] ?? 0, entry.value);
    }
    return result;
  }

  int unmatched(Iterable<String> references) => references
      .toSet()
      .where((ref) => !idsByReference.containsKey(ref))
      .length;
}
