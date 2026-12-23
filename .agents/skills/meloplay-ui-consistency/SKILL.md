---
name: meloplay-ui-consistency
description: >-
  Enforces consistent material_ui imports, theming, layout wrappers, spacing,
  localization safety, accessibility, shared widgets, and user feedback patterns
  across all Meloplay screens. Use when building or redesigning pages, views,
  dialogs, bottom sheets, or shared widgets.
---

# Meloplay UI & Design Consistency

## Now Playing and Themes

- Classic, Immersive, and Vinyl share the artwork or lyrics, metadata, utility dock, seek, transport, and Up Next order. Minimal centers playback around an inline cover and a solid surface, with Lyrics, Queue, and More below transport. Preserve safe-area clearance and 48dp touch targets. Only show a next title when the queue order is known. Share one `CurrentTrackLyricsCache` per player route instead of re-resolving lyrics in each widget.
- Treat artwork presentation and background tint as separate choices. Solid mode keeps the Immersive artwork layout, and lyrics occupy the same stage without moving the controls.
- Keep appearance previews aligned with the live player. In Themes, show editable accents only in Fixed mode and explain any fallback when artwork colors are unavailable.

## 1. Material UI & Theming
- **Always import `package:material_ui/material_ui.dart`**: Never import `package:flutter/material.dart` in `lib/` or `test/`.
- **Use `Theme.of(context)` & `ThemeColors`**: Never hardcode theme colors or read `Hive.box(...)` inside `build()`. Use `Theme.of(context).colorScheme` and `ThemeColors` helpers (`lib/src/core/design_system/theme/theme_colors.dart`) so screens react cleanly to `ThemeBloc` (Light, Dark, System, Pure Black AMOLED, Material You `dynamic_color`, Follow Now Playing, Custom Seed Color, `Inter` typography, and Accent presets).
- **Deterministic color precedence**: `Material You` → `Follow Now Playing` (artwork seed) → `Custom seed color` → `Accent preset` (Violet default). Selecting a preset clears `customSeedColor`.
- **Player background & AMOLED**: Honor `ThemeState.playerBackgroundSolid` in `PlayerPage` so pure-black AMOLED or solid surface mode is never overridden by artwork-derived tonal surfaces.
- **Density & Motion**: `ThemeState.compactDensity` controls `ThemeData.visualDensity` while keeping `48×48dp` interactive hit bounds. `ThemeState.reducedMotion` is merged into `MediaQueryData.disableAnimations` at `MyApp` so every screen honors both OS and app reduced-motion settings without forcing animations on.
- **Consistent Scaffolds**: Use `ThemedScaffold` (`lib/src/core/design_system/widgets/themed_scaffold.dart`) for standard pages and `SmartCollectionScaffold` (`lib/src/shared/media/presentation/collections/smart_collection_scaffold.dart`) for collection detail pages.

## 2. Adaptive Sizing, Accessibility & Overflow Safety
- Library song rows and fixed list extents use the same density metrics. Give count and duration separate lines in narrow toolbars and keep all sort and playback actions reachable.
- Use centralized tokens in `lib/src/core/design_system/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`, `AppSizing`) as **default** compact logical sizes — never hard-clip when system text scaling increases.
- **Touch targets & semantics**: Keep visual icons compact (`18–22dp`), while giving interactive buttons/handles `48×48dp` minimum hit bounds (`BoxConstraints(minWidth: 48, minHeight: 48)`) without overlapping hit areas. Every icon-only control (`SongListTile` queue remove/reorder, `PlayerDockAction`, `SeekBar` remaining-time toggle, `AlphabetScrubber`) must carry localized `tooltip` / `Semantics` labels and active/selected states.
- **Text scaling & short viewports**: Scale fixed row extents with `MediaQuery.textScalerOf(context)` (clamped to sane bounds), bound sheet heights to available viewport height instead of rigid fractions, and give lower player controls a scrollable fallback on short screens or large fonts.
- **Reduced motion & refresh rate**: Honor `MediaQuery.disableAnimationsOf(context)` for decorative transitions and preserve Android's system adaptive refresh rate policy by default.
- **Localization-safe layouts**: Translations in Russian, Uzbek, and Spanish can be longer than English. Wrap text in `Flexible` / `Expanded` with `maxLines: 1, overflow: TextOverflow.ellipsis` where appropriate, while preserving accessible full context.

## 3. Shared Components, Honest Feedback & Performance
- Reuse generic widgets in `lib/src/core/design_system/` and media/playback widgets in their `shared/media/` and `features/playback/` owners.
- **Operation-confirmed feedback**: Never show success snackbars before an async action (queue mutation, tag edit, backup restore, delete) has confirmed its outcome. Distinguish embedded tag writes, MediaStore-only updates, unsupported formats, permission denial, and failure; show restore preview counts and Merge/Replace mode before mutating backup data.
- **Resilient library states**: Differentiate permission denied, empty library, and refresh error (with retry) without pruning user data.
- **Performance**: Use `CurrentSongScope` (`InheritedModel`), `RepaintBoundary` on high-frequency progress widgets, generation-guarded `ArtworkMemoryCache` with byte budget and expiring negative cache, and latest-query-wins `SearchBloc`.
- Localize all user-facing strings via `AppLocalizations.of(context).tr('<key>')` across `en`, `ru`, `uz`, `es`. Keep `DeveloperCard` `'Shokh'` and `'Software Engineer'` untranslated.

- **Library grids**: Use available content width, text scale, and grid spacing to compute columns. Keep album artwork square, artist artwork circular, and genre cells typography-led. Resolve an album's actions and details through its canonical group key when available.
- **Sheet scroll ownership**: Let long-content sheets supply their own list through the shared sheet's scroll option. Keep short action and form content inside the shared sheet scroll view.

## 4. Verification
- Check Light, Dark, Pure Black (AMOLED), and dynamic themes plus long-string locales (`ru`, `es`, `uz`) and scaled fonts.
- Run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --fatal-infos`, and targeted widget/accessibility tests during iteration, plus the full gate in `AGENTS.md` before handoff. Inspect rendered screens at representative sizes and large text scales; do not treat passing widget tests as on-device verification.
