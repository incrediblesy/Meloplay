import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/update_check_service.dart';
import 'package:meloplay/src/core/shared/sheets/app_dialog.dart';
import 'package:meloplay/src/core/shared/sheets/app_update_sheet.dart';
import 'package:meloplay/src/core/shared/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/presentation/settings_page.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/search/presentation/search_page.dart';
import 'package:meloplay/src/features/home/presentation/views/albums_view.dart';
import 'package:meloplay/src/features/home/presentation/views/artists_view.dart';
import 'package:meloplay/src/features/home/presentation/views/folders_view.dart';
import 'package:meloplay/src/features/home/presentation/views/genres_view.dart';
import 'package:meloplay/src/features/home/presentation/views/playlists_view.dart';
import 'package:meloplay/src/features/home/presentation/views/songs_view.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final TabController _libraryTabController;
  final List<ScrollController> _libraryScrollControllers = List.generate(
    5,
    (_) => ScrollController(),
  );
  final ScrollController _playlistsScrollController = ScrollController();
  final ScrollController _searchScrollController = ScrollController();
  StreamSubscription<void>? _mediaChangesSub;
  int _selectedNavIndex = 0;
  int _libraryTabIndex = 0;

  void _scrollToTop(ScrollController controller) {
    if (!controller.hasClients || controller.offset <= 0) return;
    unawaited(
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _libraryTabController = TabController(length: 5, vsync: this)
      ..addListener(() {
        if (_libraryTabController.index != _libraryTabIndex) {
          setState(() => _libraryTabIndex = _libraryTabController.index);
        }
      });
    if (sl.isRegistered<MediaLibrary>()) {
      _mediaChangesSub = sl<MediaLibrary>().onLibraryChanged.listen((_) {
        if (!mounted) return;
        if (!context.read<PermissionCubit>().state.isGranted) return;
        final homeBloc = context.read<HomeBloc>();
        homeBloc.add(GetSongsEvent());
        homeBloc.add(GetAlbumsEvent(forceRefresh: true));
        homeBloc.add(GetArtistsEvent(forceRefresh: true));
        homeBloc.add(GetGenresEvent(forceRefresh: true));
      });
    }
    unawaited(_checkForUpdates());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<PermissionCubit>().state.isGranted) {
        unawaited(_promptBatteryOptimizationOnce());
      }
    });
  }

  Future<void> _promptBatteryOptimizationOnce() async {
    if (!Platform.isAndroid || !sl.isRegistered<AppStorage>()) return;
    final storage = sl<AppStorage>();
    if (storage.getValue<bool>(
      HiveBox.batteryPromptShownKey,
      defaultValue: false,
    )) {
      return;
    }
    try {
      if (await Permission.ignoreBatteryOptimizations.isGranted) {
        await storage.setValue(HiveBox.batteryPromptShownKey, true);
        return;
      }
      await storage.setValue(HiveBox.batteryPromptShownKey, true);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final allow = await showAppConfirmDialog(
        context: context,
        title: l10n.tr('backgroundPlayback'),
        message: l10n.tr('backgroundPlaybackPromptMsg'),
        confirmLabel: l10n.tr('allow'),
        cancelLabel: l10n.tr('later'),
        icon: Icons.battery_saver_rounded,
      );
      if (allow && mounted) {
        await Permission.ignoreBatteryOptimizations.request();
      }
    } catch (_) {}
  }

  Future<void> _checkForUpdates() async {
    final info = await UpdateCheckService().checkForUpdate();
    if (!mounted || info == null) return;
    await showAppUpdateSheet(context, info);
  }

  @override
  void dispose() {
    unawaited(_mediaChangesSub?.cancel());
    _libraryTabController.dispose();
    for (final controller in _libraryScrollControllers) {
      controller.dispose();
    }
    _playlistsScrollController.dispose();
    _searchScrollController.dispose();
    super.dispose();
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
              curr.errorMessage != null && prev.errorMessage != curr.errorMessage,
          listener: (context, state) {
            AppSnackBar.show(context, state.errorMessage!, isError: true);
          },
        ),
        BlocListener<HomeBloc, HomeState>(
          listenWhen: (prev, curr) =>
              curr.error != null && prev.error != curr.error,
          listener: (context, state) {
            AppSnackBar.show(context, state.error!, isError: true);
          },
        ),
        BlocListener<PermissionCubit, PermissionState>(
          listenWhen: (prev, curr) => !prev.isGranted && curr.isGranted,
          listener: (context, _) {
            final homeBloc = context.read<HomeBloc>();
            if (homeBloc.state.songs.isEmpty && !homeBloc.state.isLoading) {
              homeBloc.add(GetSongsEvent());
            }
            unawaited(_promptBatteryOptimizationOnce());
          },
        ),
      ],
      child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: ThemeColors.gradient(context)),
        child: Material(
          type: MaterialType.transparency,
          child: IndexedStack(
            index: _selectedNavIndex,
            children: [
              _buildLibraryTab(context),
              SafeArea(bottom: false, child: _buildPlaylistsTab(context)),
              SafeArea(bottom: false, child: _buildSearchTab(context)),
              const SafeArea(
                bottom: false,
                child: SettingsPage(embedded: true),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: const PlayerBottomAppBar(),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: navBg,
              border: Border(
                top: BorderSide(
                  color: colorScheme.outlineVariant.withValues(
                    alpha: isDark ? 0.2 : 0.45,
                  ),
                  width: 0.6,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _selectedNavIndex,
              onDestinationSelected: (index) {
                if (index == _selectedNavIndex) {
                  if (index == 0) {
                    _scrollToTop(
                      _libraryScrollControllers[_libraryTabController.index],
                    );
                  } else if (index == 1) {
                    _scrollToTop(_playlistsScrollController);
                  } else if (index == 2) {
                    _scrollToTop(_searchScrollController);
                  }
                  return;
                }
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() => _selectedNavIndex = index);
              },
              backgroundColor: Colors.transparent,
              elevation: 0,
              height: MediaQuery.sizeOf(context).height < 500 ? 48 : 56,
              indicatorColor: colorScheme.primary.withValues(alpha: 0.16),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.library_music_outlined),
                  selectedIcon: const Icon(Icons.library_music_rounded),
                  label: AppLocalizations.of(context).tr('library'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.queue_music_outlined),
                  selectedIcon: const Icon(Icons.queue_music_rounded),
                  label: AppLocalizations.of(context).tr('playlists'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.search_outlined),
                  selectedIcon: const Icon(Icons.search_rounded),
                  label: AppLocalizations.of(context).tr('search'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings_rounded),
                  label: AppLocalizations.of(context).tr('settings'),
                ),
              ],
            ),
          ),
        ],
      ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Text(
              l10n.tr('library'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          TabBar(
            controller: _libraryTabController,
            onTap: (index) {
              if (!_libraryTabController.indexIsChanging &&
                  index == _libraryTabController.index) {
                _scrollToTop(_libraryScrollControllers[index]);
              }
            },
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            labelPadding: const EdgeInsets.symmetric(horizontal: 14),
            indicatorSize: TabBarIndicatorSize.label,
            indicatorWeight: 3,
            indicatorColor: colorScheme.primary,
            dividerHeight: 0.6,
            dividerColor: colorScheme.outlineVariant.withValues(alpha: 0.2),
            labelColor: colorScheme.onSurface,
            unselectedLabelColor: colorScheme.onSurface.withValues(alpha: 0.52),
            labelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              l10n.tr('songs'),
              l10n.tr('albums'),
              l10n.tr('artists'),
              l10n.tr('genres'),
              l10n.tr('folders'),
            ].map((label) => Tab(height: 40, text: label)).toList(),
          ),
          Expanded(
            child: BlocBuilder<PermissionCubit, PermissionState>(
              builder: (context, permState) {
                if (permState.isChecking) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!permState.isGranted) {
                  return _buildPermissionPrompt(context);
                }
                return TabBarView(
                  controller: _libraryTabController,
                  children: [
                    SongsView(
                      scrollController: _libraryScrollControllers[0],
                      isActiveTab:
                          _selectedNavIndex == 0 && _libraryTabIndex == 0,
                    ),
                    AlbumsView(scrollController: _libraryScrollControllers[1]),
                    ArtistsView(scrollController: _libraryScrollControllers[2]),
                    GenresView(scrollController: _libraryScrollControllers[3]),
                    FoldersView(scrollController: _libraryScrollControllers[4]),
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
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            l10n.tr('playlists'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        Expanded(
          child: BlocBuilder<PermissionCubit, PermissionState>(
            builder: (context, permState) {
              if (permState.isChecking) {
                return const Center(child: CircularProgressIndicator());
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
          return const Center(child: CircularProgressIndicator());
        }
        if (!permState.isGranted) {
          return _buildPermissionPrompt(context);
        }
        return SearchPage(
          embedded: true,
          scrollController: _searchScrollController,
        );
      },
    );
  }

  Widget _buildPermissionPrompt(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.library_music_rounded,
                size: 32,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).tr('accessYourMusic'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).tr('accessYourMusicSub'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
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
