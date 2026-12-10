import 'dart:io';

import 'package:flutter/services.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Deletes the underlying audio. Reference cleanup belongs to SongRepository.
Future<bool> deleteSongFile(MediaLibrary library, SongModel song) async {
  if (Platform.isAndroid) {
    try {
      return await library.deleteSong(song.id, path: song.data);
    } on MissingPluginException {
      // Android deletion must always go through Scoped Storage authorization.
      return false;
    }
  }
  if (song.data.isNotEmpty) {
    final file = File(song.data);
    if (await file.exists()) await file.delete();
  }
  return true;
}
