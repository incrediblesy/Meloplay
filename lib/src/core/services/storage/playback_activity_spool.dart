import 'dart:convert';
import 'dart:io';

import 'package:meloplay/src/features/playback/engine/playback_accounting.dart';

/// Independent of Hive so a shutdown can preserve deltas even when Hive
/// cannot create its transaction journal.
class PlaybackActivitySpool {
  PlaybackActivitySpool({required Future<Directory> Function() directory})
    : _directory = directory;

  final Future<Directory> Function() _directory;
  final _inFlightIds = <String>{};

  void pin(String id) => _inFlightIds.add(id);
  void unpin(String id) => _inFlightIds.remove(id);

  Future<Directory> _folder() async =>
      Directory('${(await _directory()).path}/pending_playback');

  Future<List<File>> _entries() async {
    final folder = await _folder();
    try {
      return await folder
          .list(followLinks: false)
          .where((entry) => entry is File && entry.path.endsWith('.json'))
          .cast<File>()
          .toList();
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      if (code == 2 || (Platform.isWindows && code == 3)) return [];
      rethrow;
    }
  }

  String _id(File file) => file.uri.pathSegments.last.split('.').first;

  Future<Set<String>> protectedIds() async {
    final pinned = Set<String>.of(_inFlightIds);
    final files = await _entries();
    return {...pinned, ...files.map(_id), ..._inFlightIds};
  }

  Future<void> save(PlaybackActivity activity) async {
    final folder = await _folder();
    await folder.create(recursive: true);
    final path = '${folder.path}/${activity.id}.json';
    final temporary = File('$path.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'songId': activity.songId,
        'seconds': activity.seconds,
        'plays': activity.plays,
        'now': activity.now.toIso8601String(),
      }),
      flush: true,
    );
    await temporary.rename(path);
  }

  Future<void> replay(PersistPlaybackActivity persist) async {
    for (final file in await _entries()) {
      final data =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      await persist(
        activityId: _id(file),
        songId: data['songId'] as String,
        addedSeconds: data['seconds'] as int,
        addedPlays: data['plays'] as int,
        now: DateTime.parse(data['now'] as String),
      );
      await file.delete();
    }
  }
}
