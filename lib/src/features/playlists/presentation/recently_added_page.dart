import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/presentation/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class RecentlyAddedPage extends StatefulWidget {
  const RecentlyAddedPage({super.key, this.repository});

  final LibraryRepository? repository;

  @override
  State<RecentlyAddedPage> createState() => _RecentlyAddedPageState();
}

class _RecentlyAddedPageState extends State<RecentlyAddedPage> {
  List<SongModel> _songs = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecentlyAdded());
  }

  Future<void> _loadRecentlyAdded() async {
    final repo =
        widget.repository ??
        (sl.isRegistered<LibraryRepository>() ? sl<LibraryRepository>() : null);
    if (repo == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final songs = List<SongModel>.from(await repo.getSongs())
        ..sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SmartCollectionScaffold(
      title: l10n.tr('recentlyAdded'),
      icon: Icons.new_releases_rounded,
      accentColor: const Color(0xFF6366F1),
      songs: _songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noRecentlyAdded'),
      emptySubtitle: l10n.tr('recentlyAddedSub'),
      onRefresh: _loadRecentlyAdded,
    );
  }
}
