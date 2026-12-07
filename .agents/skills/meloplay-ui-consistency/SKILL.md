---
name: meloplay-ui-consistency
description: >-
  Enforces consistent material_ui imports, theming, layout wrappers, spacing,
  localization safety, shared widgets, and user feedback patterns across all
  Meloplay screens. Use when building or redesigning pages, views, dialogs,
  bottom sheets, or shared widgets.
---

# Meloplay UI & Design Consistency

## 1. Material UI & Theming
- **Always import `package:material_ui/material_ui.dart`**: Never import `package:flutter/material.dart` in `lib/` or `test/`.
- **Use `Theme.of(context)` & `ThemeColors`**: Never hardcode theme colors or read `Hive.box(...)` inside `build()`. Use `Theme.of(context).colorScheme` and `ThemeColors` helpers (`lib/src/core/theme/theme_colors.dart`) so screens react cleanly to `ThemeBloc` (Light, Dark, System, Pure Black AMOLED, Material You `dynamic_color`, `Inter` typography, and Accent presets).
- **Consistent Scaffolds**: Use `ThemedScaffold` (`lib/src/core/shared/layout/themed_scaffold.dart`) for standard pages and `SmartCollectionScaffold` (`lib/src/core/shared/layout/smart_collection_scaffold.dart`) for collection detail pages (`AlbumPage`, `ArtistPage`, `GenrePage`, `FolderPage`, `PlaylistDetailsPage`, `FavoritesPage`, `RecentsPage`, `RecentlyAddedPage`, `MostPlayedPage`) instead of duplicating `Scaffold`, `ScrollController`, collapsing `SliverAppBar`, or ambient gradient boilerplate.

## 2. Universal Sizing, Density & Overflow Safety
- Use centralized tokens in `lib/src/core/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`, `AppSizing`).
- **Compact-modern scale (no oversized chrome or text)**:
  - **Chrome heights**: `AppBar` `50px`, `TabBar` `40px`, `NavigationBar` `56px` portrait / `48px` landscape, `PlayerBottomAppBar` artwork `40px` + `16px` radius.
  - **Typography**: Top-level screen titles `22px` (`w800`), `AppBar`/sheet titles `18–19px` (`w700`), section headers `15–16px` (`w700`), list tile titles `14–14.5px` (`w600`), subtitles/metadata `12–13px`.
  - **List tiles & icons**: Keep action icons `18–22px` with `VisualDensity.compact`, no excess trailing right padding on tiles, and use `showAppBottomSheet` instead of `PopupMenuButton`.
  - **Responsive grids & landscape**: Use `AppSizing.gridColumns(width)` (`2 / 3 / 4` columns at `< 600 / 600–899 / >= 900`), and ensure every sheet, header, and player view handles short landscape viewports without `RenderFlex` overflow.
- **Localization-safe layouts**: Translations in Russian, Uzbek, and Spanish can be significantly longer than English. Inside `Row`s, action bars, and cards, wrap text in `Flexible` / `Expanded` with `maxLines: 1, overflow: TextOverflow.ellipsis` (or `FittedBox` / `MarqueeText` where appropriate) to prevent `RenderFlex` overflows.

## 3. Shared Components, Localization & Feedback
- Reuse shared widgets in `lib/src/core/shared/{layout,player,sheets,songs}/`: `SmartCollectionScaffold`, `LibrarySectionBar`, `SortPillButton`, `showCollectionSortSheet`, `SongListTile`, `SongSelectionHeaderBar`, `SongSelectionActionBar`, `showSongOptionsSheet`, `CurrentSongScope`, `SeekBar`, `PlayerBottomAppBar`, `PlayShuffleBar`, `EmptyStateView`, `MediaCollectionHeader` (`buildCollectionAmbientGradient`, `formatTotalRuntime`), `CachedArtwork`, `MarqueeText`, `showAppBottomSheet`, `showAppConfirmDialog`, and `showAppTextInputDialog`.
- **Performance & Smoothness**: Use `CurrentSongScope` (`InheritedModel`) rather than per-row `BlocSelector`s in song lists, wrap high-frequency progress widgets (`SeekBar`, `PlayerBottomAppBar`) in `RepaintBoundary`, use native Android scroll physics (`AlwaysScrollableScrollPhysics`), and keep `ArtworkMemoryCache` concurrency-throttled (`decodeSize: 128` for list thumbnails, `512` for grids/headers, `900` for player).
- Localize all user-facing strings via `AppLocalizations.of(context).tr('<key>')` (including interpolated counts using `songSingular` / `songPlural`). Keep `_DeveloperCard` `'Shokh'` and `'Software Engineer'` untranslated.
- Display feedback via `AppSnackBar.show(...)` (`lib/src/core/helpers/app_snackbar.dart`).

## 4. Verification
- Check Light, Dark, and Pure Black (AMOLED) themes plus long-string locales (`ru`, `es`, `uz`) for contrast and zero overflow.
- Run `flutter analyze` and widget tests for modified screens/widgets.
