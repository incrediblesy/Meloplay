import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/collection_actions.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/quick_play_button.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class FolderGroup {
  const FolderGroup({
    required this.path,
    required this.name,
    required this.songs,
  });

  final String path;
  final String name;
  final List<SongModel> songs;
}

/// Groups songs by their parent directory path, sorted alphabetically by folder name.
List<FolderGroup> groupSongsByFolder(List<SongModel> songs) {
  final map = <String, List<SongModel>>{};
  for (final song in songs) {
    final normalized = song.data.replaceAll('\\', '/');
    final lastSlash = normalized.lastIndexOf('/');
    final parentPath = lastSlash > 0
        ? normalized.substring(0, lastSlash)
        : (lastSlash == 0 ? '/' : '.');
    map.putIfAbsent(parentPath, () => []).add(song);
  }

  final folders = map.entries.map((entry) {
    final segments = entry.key.split('/').where((s) => s.isNotEmpty).toList();
    final name = segments.isNotEmpty ? segments.last : 'Storage';
    return FolderGroup(path: entry.key, name: name, songs: entry.value);
  }).toList();

  folders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return folders;
}

String _formatFolderPath(String rawPath) {
  final normalized = rawPath.replaceAll('\\', '/');
  final stripped = normalized.replaceFirst(
    RegExp(r'^/storage/(?:emulated/\d+|[^/]+)/?'),
    '',
  );
  return stripped.isEmpty ? 'Internal Storage' : stripped;
}

class FoldersView extends StatelessWidget {
  const FoldersView({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.songs != curr.songs || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.songs.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final folders = groupSongsByFolder(state.songs);
        if (folders.isEmpty) {
          final l10n = AppLocalizations.of(context);
          return EmptyStateView(
            icon: Icons.folder_open_rounded,
            title: l10n.tr('noFolders'),
            subtitle: l10n.tr('noFoldersSub'),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HomeBloc>().add(GetSongsEvent());
          },
          child: ListView.separated(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: folders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final folder = folders[index];
              return Material(
                color: ThemeColors.cardSurface(context),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(
                    context,
                  ).pushNamed(AppRouter.folderRoute, arguments: folder),
                  onLongPress: () => showCollectionActionsSheet(
                    context: context,
                    title: folder.name,
                    subtitle:
                        '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'}',
                    fetchSongs: () async => folder.songs,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: ThemeColors.borderColor(context),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.folder_rounded,
                            color: colorScheme.primary,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                folder.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${folder.songs.length} ${folder.songs.length == 1 ? 'song' : 'songs'} • ${_formatFolderPath(folder.path)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.58,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        QuickPlayButton(
                          iconSize: 18,
                          padding: const EdgeInsets.all(6),
                          onTap: () => playCollection(
                            context,
                            () async => folder.songs,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
