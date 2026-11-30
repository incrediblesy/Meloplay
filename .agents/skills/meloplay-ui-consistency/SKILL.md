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
- **Use `Theme.of(context)` & `ThemeColors`**: Never hardcode theme colors or read `Hive.box(...)` inside `build()`. Use `Theme.of(context).colorScheme` and `ThemeColors` helpers (`lib/src/core/theme/theme_colors.dart`) so screens react cleanly to `ThemeBloc` (Light, Dark, System, Pure Black AMOLED, and Accent presets).
- **Consistent Scaffold**: Use `ThemedScaffold` (`lib/src/core/shared/themed_scaffold.dart`) across pages instead of duplicating custom `Scaffold` + background gradients.

## 2. Layout, Spacing & Overflow Safety
- Use centralized tokens in `lib/src/core/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`).
- **Localization-safe layouts**: Translations in Russian, Uzbek, and Spanish can be significantly longer than English. Inside `Row`s, action bars, and cards, wrap text in `Flexible` / `Expanded` with `maxLines: 1, overflow: TextOverflow.ellipsis` (or `FittedBox` / `MarqueeText` where appropriate) to prevent `RenderFlex` overflows.

## 3. Shared Components, Localization & Feedback
- Reuse shared widgets in `lib/src/core/shared/`: `SongListTile`, `SeekBar`, `PlayerBottomAppBar`, `PlayShuffleBar`, `EmptyStateView`, `MediaCollectionHeader`, `CachedArtwork`, `MarqueeText`, `showAppBottomSheet`, `showAppConfirmDialog`, and `showAppTextInputDialog`.
- Localize all user-facing strings via `AppLocalizations.of(context).tr('<key>')` (including interpolated counts using `songSingular` / `songPlural`). Keep `_DeveloperCard` `'Shokh'` and `'Software Engineer'` untranslated.
- Display feedback via `AppSnackBar.show(...)` (`lib/src/core/helpers/app_snackbar.dart`).

## 4. Verification
- Check Light, Dark, and Pure Black (AMOLED) themes plus long-string locales (`ru`, `es`, `uz`) for contrast and zero overflow.
- Run `flutter analyze` and widget tests for modified screens/widgets.
