import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Injects the lyrics feature's canvas into playback layouts from app wiring.
typedef PlayerLyricsBuilder = Widget Function(
  BuildContext context,
  SongModel song,
);
