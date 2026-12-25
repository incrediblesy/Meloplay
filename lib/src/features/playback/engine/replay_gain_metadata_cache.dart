import 'dart:io';

import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';

/// Bounded LRU cache for per-file ReplayGain metadata.
class ReplayGainMetadataCache {
  ReplayGainMetadataCache({this.maxEntries = 256}) : assert(maxEntries > 0);

  final int maxEntries;
  final Map<String, ReplayGainTags?> _entries = {};

  int get length => _entries.length;

  Future<String> keyForPath(String path) async {
    try {
      final stat = await File(path).stat();
      if (stat.type == FileSystemEntityType.file) {
        return '$path|${stat.size}|${stat.modified.millisecondsSinceEpoch}';
      }
    } catch (_) {
      // Missing/inaccessible files still get a path-keyed, in-memory entry.
    }
    return path;
  }

  ({bool found, ReplayGainTags? tags}) get(String key) {
    if (!_entries.containsKey(key)) return (found: false, tags: null);
    final tags = _entries.remove(key);
    _entries[key] = tags;
    return (found: true, tags: tags);
  }

  void put(String key, ReplayGainTags? tags) {
    _entries.remove(key);
    _entries[key] = tags;
    if (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  void invalidate([String? filePath]) {
    if (filePath == null) {
      _entries.clear();
    } else {
      _entries.removeWhere(
        (key, _) => key == filePath || key.startsWith('$filePath|'),
      );
    }
  }
}
