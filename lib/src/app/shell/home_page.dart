import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/shared/presentation/layout/primary_tab_header.dart';
import 'package:meloplay/src/shared/presentation/sheets/app_update_sheet.dart';
import 'package:meloplay/src/app/widgets/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/search/presentation/search_page.dart';
import 'package:meloplay/src/features/library/presentation/albums/albums_view.dart';
import 'package:meloplay/src/features/library/presentation/artists/artists_view.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/features/library/presentation/genres/genres_view.dart';
import 'package:meloplay/src/features/home/presentation/views/home_tab_view.dart';
import 'package:meloplay/src/features/playlists/presentation/playlists_view.dart';
import 'package:meloplay/src/features/library/presentation/songs/songs_view.dart';
import 'package:meloplay/src/shared/presentation/sheets/library_tabs_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/shared/presentation/config/library_tabs_config.dart';
import 'package:meloplay/src/core/services/preferences/app_storage_preferences.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';
import 'package:meloplay/src/core/design_system/widgets/immersive_scaffold.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late TabController _libraryTabController;
  late List<String> _visibleLibraryTabs;
  final Map<String, ScrollController> _libraryScrollControllers = {
    for (final id in defaultLibraryTabOrder) id: ScrollController(),
  };
  final ScrollController _homeScrollController = ScrollController();
  final ScrollController _playlistsScrollController = ScrollController();
  final ScrollController _searchScrollController = ScrollController();
  StreamSubscription<void>? _mediaChangesSub;
  int _selectedNavIndex = 1; // Default to Library for existing users.
  int _libraryTabIndex = 0;

  void _scrollToTop(ScrollController controller) {
    if (!controller.hasClients || controller.offset <= 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpTo(0);
      return;
    }
    unawaited(
      controller.animateTo(
        0,
        duration: AppMotion.slow,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    try {
      final startup = context.read<ThemeBloc>().state.startupDestination;
      _selectedNavIndex = startup == 'home' ? 0 : 1;
    } catch (_) {
      _selectedNavIndex = 1;
    }
    _visibleLibraryTabs = resolveVisibleLibraryTabs(
      sl.isRegistered<AppStorage>()
          ? AppStoragePreferences(sl<AppStorage>())
          : null,
    );
    _libraryTabController = _createLibraryTabController(
      _visibleLibraryTabs.length,
    );
    if (sl.isRegistered<MediaLibrary>()) {
      _mediaChangesSub = sl<MediaLibrary>().onLibraryChanged.listen((_) {
        if (!mounted) return;
        if (!context.read<PermissionCubit>().state.isGranted) return;
        final homeBloc = context.read<LibraryBloc>();
        homeBloc.add(GetSongsEvent());
        homeBloc.add(GetAlbumsEvent(forceRefresh: true));
        homeBloc.add(GetArtistsEvent(forceRefresh: true));
        homeBloc.add(GetGenresEvent(forceRefresh: true));
      });
    }
    unawaited(_checkForUpdates());
  }

  Future<void> _checkForUpdates() async {
    final autoCheck =
        sl.isRegistered<AppStorage>() &&
        sl<AppStorage>().getValue<bool>(
          HiveBox.autoUpdateCheckKey,
          defaultValue: false,
        );
    if (!autoCheck) return;
    final info = await UpdateCheckService().checkForUpdate();
    if (!mounted || info == null) return;
    await showAppUpdateSheet(context, info);
  }

  TabController _createLibraryTabController(
    int length, {
    int initialIndex = 0,
  }) {
    final safeIndex = initialIndex.clamp(0, length - 1);
    return TabController(length: length, initialIndex: safeIndex, vsync: this)
      ..addListener(() {
        if (_libraryTabController.index != _libraryTabIndex) {
          setState(() => _libraryTabIndex = _libraryTabController.index);
        }
      });
  }

  void _reloadLibraryTabs() {
    final nextTabs = resolveVisibleLibraryTabs(
      sl.isRegistered<AppStorage>()
          ? AppStoragePreferences(sl<AppStorage>())
          : null,
    );
    final changed =
        nextTabs.length != _visibleLibraryTabs.length ||
        [
          for (var i = 0; i < nextTabs.length; i++)
            nextTabs[i] != _visibleLibraryTabs[i],
        ].any((diff) => diff);
    if (!changed) return;

    final currentTabId = _libraryTabIndex < _visibleLibraryTabs.length
        ? _visibleLibraryTabs[_libraryTabIndex]
        : null;
    final nextIndex = currentTabId != null
        ? nextTabs.indexOf(currentTabId).clamp(0, nextTabs.length - 1)
        : 0;
    final oldController = _libraryTabController;
    setState(() {
      _visibleLibraryTabs = nextTabs;
      _libraryTabIndex = nextIndex;
      _libraryTabController = _createLibraryTabController(
        nextTabs.length,
        initialIndex: nextIndex,
      );
    });
    oldController.dispose();
  }

  @override
  void dispose() {
    unawaited(_mediaChangesSub?.cancel());
    _libraryTabController.dispose();
    for (final controller in _libraryScrollControllers.values) {
      controller.dispose();
    }
    _homeScrollController.dispose();
    _playlistsScrollController.dispose();
    _searchScrollController.dispose();
    super.dispose();
  }

  void _onNavDestinationSelected(int index) {
    if (index == _selectedNavIndex) {
      if (index == 0) {
        _scrollToTop(_homeScrollController);
      } else if (index == 1) {
        final tabId = _visibleLibraryTabs[_libraryTabController.index];
        final ctrl = _libraryScrollControllers[tabId];
        if (ctrl != null) _scrollToTop(ctrl);
      } else if (index == 2) {
        _scrollToTop(_playlistsScrollController);
      } else if (index == 3) {
        _scrollToTop(_searchScrollController);
      }
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedNavIndex = index);
  }

  void _openSettings() {
    unawaited(
      Navigator.of(context).pushNamed(AppRouter.settingsRoute).then((_) {
        if (mounted) {
          _reloadLibraryTabs();
          setState(() {});
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navBg = ThemeColors.navBarSurface(context);

    return MultiBlocListener(
      listeners: [
        BlocListener<PlayerBloc, PlayerState>(
          listenWhen: (prev, curr) =>
              curr.errorMessage != null &&
              prev.errorMessage != curr.errorMessage,
          listener: (context, state) {
            final l10n = AppLocalizations.of(context);
            final key = state.errorMessage!;
            AppSnackBar.show(
              context,
              key == 'playbackTrackFailed'
                  ? l10n.tr(key, {'title': state.currentSong?.title ?? ''})
                  : l10n.tr(key),
              isError: true,
            );
          },
        ),
        BlocListener<LibraryBloc, LibraryState>(
          listenWhen: (prev, curr) =>
              curr.error != null && prev.error != curr.error,
          listener: (context, state) {
            AppSnackBar.show(
              context,
              AppLocalizations.of(context).tr(state.error!),
              isError: true,
            );
          },
        ),
        BlocListener<PermissionCubit, PermissionState>(
          listenWhen: (prev, curr) => !prev.isGranted && curr.isGranted,
          listener: (context, _) {
            final homeBloc = context.read<LibraryBloc>();
            if (homeBloc.state.songs.isEmpty && !homeBloc.state.isLoading) {
              homeBloc.add(GetSongsEvent());
            }
          },
        ),
      ],
      child: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

          final bodyContent = DecoratedBox(
            decoration: BoxDecoration(gradient: ThemeColors.gradient(context)),
            child: Material(
              type: MaterialType.transparency,
              child: IndexedStack(
                index: _selectedNavIndex,
                children: [
                  SafeArea(
                    bottom: false,
                    child: HomeTabView(
                      scrollController: _homeScrollController,
                      onOpenSettings: _openSettings,
                    ),
                  ),
                  _buildLibraryTab(context),
                  SafeArea(bottom: false, child: _buildPlaylistsTab(context)),
                  SafeArea(bottom: false, child: _buildSearchTab(context)),
                ],
              ),
            ),
          );

          final navBarWidget = DecoratedBox(
            decoration: BoxDecoration(
              color: navBg,
              border: Border(
                top: BorderSide(
                  color: colorScheme.outlineVariant.withValues(
                    alpha: isDark ? 0.2 : 0.45,
                  ),
                  width: AppSizing.strokeHairline,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _selectedNavIndex,
              onDestinationSelected: _onNavDestinationSelected,
              backgroundColor: Colors.transparent,
              elevation: 0,
              height: MediaQuery.sizeOf(context).height < 500 ? 48 : 56,
              indicatorColor: colorScheme.primary.withValues(alpha: 0.16),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home_rounded),
                  label: l10n.tr('home'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.library_music_outlined),
                  selectedIcon: const Icon(Icons.library_music_rounded),
                  label: l10n.tr('library'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.queue_music_outlined),
                  selectedIcon: const Icon(Icons.queue_music_rounded),
                  label: l10n.tr('playlists'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.search_outlined),
                  selectedIcon: const Icon(Icons.search_rounded),
                  label: l10n.tr('search'),
                ),
              ],
            ),
          );

          return ImmersiveScaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: bodyContent,
            bottomNavigationBar: isKeyboardOpen
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MediaQuery.removePadding(
                        context: context,
                        removeBottom: true,
                        child: const PlayerBottomAppBar(),
                      ),
                      navBarWidget,
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildLibraryTab(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrimaryTabHeader(
            title: l10n.tr('library'),
            titleSize: 26,
            onOpenSettings: _openSettings,
            trailingAction: IconButton(
              icon: const Icon(Icons.tune_rounded, size: AppSizing.size21),
              tooltip: l10n.tr('libraryTabsCustomize'),
              onPressed: () => showCustomizeLibraryTabsSheet(
                context,
                onChanged: _reloadLibraryTabs,
              ),
            ),
          ),
          TabBar(
            controller: _libraryTabController,
            onTap: (index) {
              if (!_libraryTabController.indexIsChanging &&
                  index == _libraryTabController.index) {
                final tabId = _visibleLibraryTabs[index];
                final ctrl = _libraryScrollControllers[tabId];
                if (ctrl != null) _scrollToTop(ctrl);
              }
            },
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            labelPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smMd,
            ),
            indicatorSize: TabBarIndicatorSize.label,
            indicatorWeight: 3,
            indicatorColor: colorScheme.primary,
            dividerHeight: 0.6,
            dividerColor: colorScheme.outlineVariant.withValues(alpha: 0.2),
            labelColor: colorScheme.onSurface,
            unselectedLabelColor: colorScheme.onSurface.withValues(alpha: 0.52),
            labelStyle: const TextStyle(
              fontSize: AppSizing.font14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: AppSizing.font14,
              fontWeight: FontWeight.w500,
            ),
            tabs: _visibleLibraryTabs
                .map(
                  (id) => Tab(
                    height: AppSizing.size48,
                    text: libraryTabLabel(l10n, id),
                  ),
                )
                .toList(),
          ),
          Expanded(
            child: BlocBuilder<PermissionCubit, PermissionState>(
              builder: (context, permState) {
                if (permState.isChecking) {
                  return const AppLoadingView();
                }
                if (!permState.isGranted) {
                  return _buildPermissionPrompt(context);
                }
                return TabBarView(
                  key: ValueKey(_visibleLibraryTabs.join(',')),
                  controller: _libraryTabController,
                  children: [
                    for (var i = 0; i < _visibleLibraryTabs.length; i++)
                      switch (_visibleLibraryTabs[i]) {
                        'songs' => SongsView(
                          scrollController: _libraryScrollControllers['songs']!,
                          isActiveTab:
                              _selectedNavIndex == 1 && _libraryTabIndex == i,
                        ),
                        'albums' => AlbumsView(
                          scrollController:
                              _libraryScrollControllers['albums']!,
                        ),
                        'artists' => ArtistsView(
                          scrollController:
                              _libraryScrollControllers['artists']!,
                        ),
                        'genres' => GenresView(
                          scrollController:
                              _libraryScrollControllers['genres']!,
                        ),
                        'folders' => FoldersView(
                          scrollController:
                              _libraryScrollControllers['folders']!,
                        ),
                        _ => SongsView(
                          scrollController: _libraryScrollControllers['songs']!,
                          isActiveTab:
                              _selectedNavIndex == 1 && _libraryTabIndex == i,
                        ),
                      },
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistsTab(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PrimaryTabHeader(
          title: l10n.tr('playlists'),
          onOpenSettings: _openSettings,
        ),
        Expanded(
          child: BlocBuilder<PermissionCubit, PermissionState>(
            builder: (context, permState) {
              if (permState.isChecking) {
                return const AppLoadingView();
              }
              if (!permState.isGranted) {
                return _buildPermissionPrompt(context);
              }
              return PlaylistsView(
                scrollController: _playlistsScrollController,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchTab(BuildContext context) {
    return BlocBuilder<PermissionCubit, PermissionState>(
      builder: (context, permState) {
        if (permState.isChecking) {
          return const AppLoadingView();
        }
        if (!permState.isGranted) {
          return _buildPermissionPrompt(context);
        }
        return SearchPage(
          embedded: true,
          scrollController: _searchScrollController,
          onOpenSettings: _openSettings,
        );
      },
    );
  }

  Widget _buildPermissionPrompt(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lgXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: AppSizing.size68,
              height: AppSizing.size68,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.library_music_rounded,
                size: AppSizing.size32,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              AppLocalizations.of(context).tr('accessYourMusic'),
              style: TextStyle(
                fontSize: AppSizing.font18,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              AppLocalizations.of(context).tr('accessYourMusicSub'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppSizing.font14,
                color: colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: AppSpacing.lgSm),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.smMd,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton(
                  onPressed: () => context
                      .read<PermissionCubit>()
                      .checkAndRequest(retry: true),
                  child: Text(
                    AppLocalizations.of(context).tr('grantPermission'),
                  ),
                ),
                TextButton(
                  onPressed: openAppSettings,
                  child: Text(AppLocalizations.of(context).tr('openSettings')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
