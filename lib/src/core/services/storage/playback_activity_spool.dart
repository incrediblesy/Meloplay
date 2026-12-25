import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/services/storage/playback_activity.dart';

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
      final String songId;
      final int seconds;
      final int plays;
      final DateTime now;
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map) throw const FormatException('Invalid spool entry');
        final data = Map<String, Object?>.from(decoded);
        final rawSongId = data['songId'];
        final rawSeconds = data['seconds'];
        final rawPlays = data['plays'];
        final rawNow = data['now'];
        if (rawSongId is! String ||
            rawSongId.isEmpty ||
            rawSeconds is! int ||
            rawSeconds < 0 ||
            rawPlays is! int ||
            rawPlays < 0 ||
            rawNow is! String) {
          throw const FormatException('Invalid spool entry');
        }
        songId = rawSongId;
        seconds = rawSeconds;
        plays = rawPlays;
        now = DateTime.parse(rawNow);
      } catch (error, stack) {
        // A single corrupt/unreadable spool file must not brick startup recovery.
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'PlaybackActivitySpoolReplay',
          ),
        );
        try {
          await file.delete();
        } catch (deleteError, deleteStack) {
          unawaited(
            ErrorLogger.instance.recordError(
              deleteError,
              deleteStack,
              context: 'PlaybackActivitySpoolCleanup',
            ),
          );
        }
        continue;
      }
      // Persistence failures must propagate so recovery stays gated and the
      // spool file is retried later; only malformed files are discarded.
      await persist(
        activityId: _id(file),
        songId: songId,
        addedSeconds: seconds,
        addedPlays: plays,
        now: now,
      );
      try {
        await file.delete();
      } catch (error, stack) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'PlaybackActivitySpoolDelete',
          ),
        );
      }
    }
  }
}
