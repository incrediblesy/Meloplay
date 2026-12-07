import 'package:material_ui/material_ui.dart';

/// Broadcasts the currently playing song ID using an [InheritedModel] keyed by
/// song ID so only the previously-playing and newly-playing [SongListTile]
/// rebuild on track change — without mounting a [BlocSelector] per row.
class CurrentSongScope extends InheritedModel<String> {
  const CurrentSongScope({
    super.key,
    required this.currentSongId,
    required super.child,
  });

  final String? currentSongId;

  /// Returns `true` if [songId] is currently playing, `false` if not, or
  /// `null` if no [CurrentSongScope] exists above [context].
  static bool? maybeIsCurrent(BuildContext context, String songId) {
    final scope = InheritedModel.inheritFrom<CurrentSongScope>(
      context,
      aspect: songId,
    );
    if (scope == null) return null;
    return scope.currentSongId == songId;
  }

  @override
  bool updateShouldNotify(CurrentSongScope oldWidget) =>
      currentSongId != oldWidget.currentSongId;

  @override
  bool updateShouldNotifyDependent(
    CurrentSongScope oldWidget,
    Set<String> dependencies,
  ) {
    final prev = oldWidget.currentSongId;
    final curr = currentSongId;
    return (prev != null && dependencies.contains(prev)) ||
        (curr != null && dependencies.contains(curr));
  }
}
