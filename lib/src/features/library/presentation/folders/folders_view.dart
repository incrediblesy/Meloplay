import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/widgets/songs/collection_actions.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/shared/media/presentation/songs/quick_play_button.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

enum _FolderSort { nameAZ, nameZA, mostTracks }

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
    final name = segments.isNotEmpty ? segments.last : '/';
    return FolderGroup(path: entry.key, name: name, songs: entry.value);
  }).toList();

  folders.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return folders;
}

String _formatFolderPath(String rawPath, AppLocalizations l10n) {
  final normalized = rawPath.replaceAll('\\', '/');
  final stripped = normalized.replaceFirst(
    RegExp(r'^/storage/(?:emulated/\d+|[^/]+)/?'),
    '',
  );
  return stripped.isEmpty ? l10n.tr('internalStorage') : stripped;
}

class FoldersView extends StatefulWidget {
  const FoldersView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<FoldersView> createState() => _FoldersViewState();
}

class _FoldersViewState extends State<FoldersView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  _FolderSort _sort = _FolderSort.nameAZ;

  @override
  void initState() {
    super.initState();
    if (AppScope.maybe<AppPreferences>(context) != null) {
      final sortIdx = AppScope.require<AppPreferences>(context)
          .getOrDefault<int>(PreferenceKey.foldersSort, 0);
      if (sortIdx >= 0 && sortIdx < _FolderSort.values.length) {
        _sort = _FolderSort.values[sortIdx];
      }
    }
  }

  String _sortLabel(AppLocalizations l10n) => switch (_sort) {
    _FolderSort.nameAZ => l10n.tr('sortNameAZ'),
    _FolderSort.nameZA => l10n.tr('sortNameZA'),
    _FolderSort.mostTracks => l10n.tr('sortMostTracks'),
  };

  List<FolderGroup> _sortedFolders(List<FolderGroup> folders) {
    final list = List<FolderGroup>.from(folders);
    switch (_sort) {
      case _FolderSort.nameAZ:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _FolderSort.nameZA:
        list.sort(
          (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        );
      case _FolderSort.mostTracks:
        list.sort((a, b) => b.songs.length.compareTo(a.songs.length));
    }
    return list;
  }

  void _openSortSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showCollectionSortSheet<_FolderSort>(
      context: context,
      title: l10n.tr('sortBy'),
      current: _sort,
      options: [
        CollectionSortOption(
          value: _FolderSort.nameAZ,
          label: l10n.tr('sortNameAZ'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _FolderSort.nameZA,
          label: l10n.tr('sortNameZA'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _FolderSort.mostTracks,
          label: l10n.tr('sortMostTracks'),
          icon: Icons.format_list_numbered_rounded,
        ),
      ],
      onSelected: (value) {
        setState(() => _sort = value);
        if (AppScope.maybe<AppPreferences>(context) != null) {
          unawaited(
            AppScope.require<AppPreferences>(context)
                .set(PreferenceKey.foldersSort, value.index),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<LibraryBloc, LibraryState>(
      buildWhen: (prev, curr) =>
          prev.songs != curr.songs || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.songs.isEmpty) {
          return const AppLoadingView();
        }

        final l10n = AppLocalizations.of(context);
        final folders = _sortedFolders(groupSongsByFolder(state.songs));
        if (folders.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              final bloc = context.read<LibraryBloc>();
              bloc.add(GetSongsEvent());
              await bloc.stream
                  .firstWhere((s) => !s.isLoading)
                  .timeout(
                    const Duration(seconds: 5),
                    onTimeout: () => bloc.state,
                  );
            },
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: EmptyStateView(
                    icon: Icons.folder_open_rounded,
                    title: l10n.tr('noFolders'),
                    subtitle: l10n.tr('noFoldersSub'),
                  ),
                ),
              ),
            ),
          );
        }

        final summary =
            '${folders.length} ${folders.length == 1 ? l10n.tr('folderSingular') : l10n.tr('folders').toLowerCase()}';

        return RefreshIndicator(
          onRefresh: () async {
            final bloc = context.read<LibraryBloc>();
            bloc.add(GetSongsEvent());
            await bloc.stream
                .firstWhere((s) => !s.isLoading)
                .timeout(
                  const Duration(seconds: 5),
                  onTimeout: () => bloc.state,
                );
          },
          child: CustomScrollView(
            controller: widget.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: LibrarySectionBar(
                  summary: summary,
                  sortLabel: _sortLabel(l10n),
                  onSort: () => _openSortSheet(context),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                sliver: SliverList.separated(
                  itemCount: folders.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.smLg),
                  itemBuilder: (context, index) {
                    final folder = folders[index];
                    final songCountText =
                        '${folder.songs.length} ${l10n.tr(folder.songs.length == 1 ? 'songSingular' : 'songPlural')}';
                    return Material(
                      color: ThemeColors.surfaceSubtle(context),
                      borderRadius: BorderRadius.circular(AppRadius.soft),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.soft),
                        onTap: () => Navigator.of(
                          context,
                        ).pushNamed(AppRouter.folderRoute, arguments: folder),
                        onLongPress: () => showCollectionActionsSheet(
                          context: context,
                          title: folder.name,
                          subtitle: songCountText,
                          fetchSongs: () async => folder.songs,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.smMd,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.folder_outlined,
                                size: AppSizing.size28,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.mdSm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      folder.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: AppSizing.font16,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      '$songCountText • ${_formatFolderPath(folder.path, l10n)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: AppSizing.font12,
                                        color: colorScheme.onSurface.withValues(
                                          alpha: 0.58,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              QuickPlayButton(
                                iconSize: 18,
                                padding: const EdgeInsets.all(AppSpacing.xsSm),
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
              ),
            ],
          ),
        );
      },
    );
  }
}
