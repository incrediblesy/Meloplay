import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';

part 'theme_event.dart';
part 'theme_state.dart';

class ThemeBloc extends Bloc<ThemeEvent, ThemeState> {
  ThemeBloc({required AppStorage storage})
    : _storage = storage,
      super(_initialState(storage)) {
    on<ChangeThemeMode>((event, emit) async {
      await _storage.setValue(HiveBox.themeModeKey, event.themeMode.index);
      emit(state.copyWith(themeMode: event.themeMode));
    });

    on<ChangeAccent>((event, emit) async {
      final accent = AppAccents.byName(event.accentName);
      await _storage.setValue(HiveBox.themeKey, accent.name);
      await _storage.deleteValue(HiveBox.customSeedColorKey);
      emit(state.copyWith(accentName: accent.name, clearCustomSeedColor: true));
    });

    on<ToggleAmoledBlack>((event, emit) async {
      await _storage.setValue(HiveBox.amoledBlackKey, event.enabled);
      emit(state.copyWith(amoledBlack: event.enabled));
    });

    on<ReloadTheme>((event, emit) {
      emit(_initialState(_storage));
    });

    on<ToggleDynamicColor>((event, emit) async {
      await _storage.setValue(HiveBox.dynamicColorKey, event.enabled);
      if (event.enabled && state.useArtworkColor) {
        await _storage.setValue(HiveBox.artworkColorKey, false);
      }
      emit(
        state.copyWith(
          useDynamicColor: event.enabled,
          useArtworkColor: event.enabled ? false : null,
        ),
      );
    });

    on<ToggleArtworkColor>((event, emit) async {
      await _storage.setValue(HiveBox.artworkColorKey, event.enabled);
      if (event.enabled && state.useDynamicColor) {
        await _storage.setValue(HiveBox.dynamicColorKey, false);
      }
      emit(
        state.copyWith(
          useArtworkColor: event.enabled,
          useDynamicColor: event.enabled ? false : null,
        ),
      );
    });

    on<UpdateArtworkColor>((event, emit) {
      if (event.color == state.artworkSeedColor) return;
      emit(
        state.copyWith(
          artworkSeedColor: event.color,
          clearArtworkSeedColor: event.color == null,
        ),
      );
    });

    on<SetCustomSeedColor>((event, emit) async {
      if (event.colorValue == null) {
        await _storage.deleteValue(HiveBox.customSeedColorKey);
        emit(state.copyWith(clearCustomSeedColor: true));
      } else {
        final opaque = 0xFF000000 | (event.colorValue! & 0x00FFFFFF);
        await _storage.setValue(HiveBox.customSeedColorKey, opaque);
        emit(state.copyWith(customSeedColorValue: opaque));
      }
    });

    on<TogglePlayerBackgroundSolid>((event, emit) async {
      await _storage.setValue(HiveBox.playerBackgroundSolidKey, event.enabled);
      emit(state.copyWith(playerBackgroundSolid: event.enabled));
    });

    on<ToggleCompactDensity>((event, emit) async {
      await _storage.setValue(HiveBox.compactDensityKey, event.enabled);
      emit(state.copyWith(compactDensity: event.enabled));
    });

    on<ToggleReducedMotion>((event, emit) async {
      await _storage.setValue(HiveBox.reducedMotionKey, event.enabled);
      emit(state.copyWith(reducedMotion: event.enabled));
    });

    on<ChangePlayerStyle>((event, emit) async {
      await _storage.setValue(HiveBox.playerStyleKey, event.style.name);
      emit(state.copyWith(playerStyle: event.style));
    });

    on<ToggleFloatingMiniPlayer>((event, emit) async {
      await _storage.setValue(HiveBox.floatingMiniPlayerKey, event.enabled);
      emit(state.copyWith(floatingMiniPlayer: event.enabled));
    });

    on<ChangeStartupDestination>((event, emit) async {
      final normalized = event.destination == 'home' ? 'home' : 'library';
      await _storage.setValue(HiveBox.startupDestinationKey, normalized);
      emit(state.copyWith(startupDestination: normalized));
    });

    on<ChangeTheme>((event, emit) async {
      final accent = AppAccents.byName(event.theme);
      await _storage.setValue(HiveBox.themeKey, accent.name);

      if (event.theme == 'White') {
        await _storage.setValue(HiveBox.themeModeKey, ThemeMode.light.index);
        emit(
          state.copyWith(accentName: accent.name, themeMode: ThemeMode.light),
        );
      } else if (event.theme == 'Black') {
        await _storage.setValue(HiveBox.themeModeKey, ThemeMode.dark.index);
        await _storage.setValue(HiveBox.amoledBlackKey, true);
        emit(
          state.copyWith(
            accentName: accent.name,
            themeMode: ThemeMode.dark,
            amoledBlack: true,
          ),
        );
      } else {
        emit(state.copyWith(accentName: accent.name));
      }
    });
  }

  final AppStorage _storage;

  static ThemeState _initialState(AppStorage storage) {
    final rawAccent = storage.getValue<String>(
      HiveBox.themeKey,
      defaultValue: AppAccents.violet.name,
    );
    final accent = AppAccents.byName(rawAccent);

    final rawModeIndex = storage.getNullable<int>(HiveBox.themeModeKey);
    ThemeMode mode;
    if (rawModeIndex != null &&
        rawModeIndex >= 0 &&
        rawModeIndex < ThemeMode.values.length) {
      mode = ThemeMode.values[rawModeIndex];
    } else if (rawAccent == 'White') {
      mode = ThemeMode.light;
    } else {
      mode = ThemeMode.system;
    }

    final amoled = storage.getValue<bool>(
      HiveBox.amoledBlackKey,
      defaultValue: rawAccent == 'Black',
    );

    final useDynamicColor = storage.getValue<bool>(
      HiveBox.dynamicColorKey,
      defaultValue: false,
    );

    final useArtworkColor = storage.getValue<bool>(
      HiveBox.artworkColorKey,
      defaultValue: false,
    );

    final rawCustomSeed = storage.getNullable<int>(HiveBox.customSeedColorKey);
    final customSeedColorValue =
        rawCustomSeed != null &&
            rawCustomSeed >= 0 &&
            rawCustomSeed <= 0xFFFFFFFF
        ? (0xFF000000 | (rawCustomSeed & 0x00FFFFFF))
        : null;

    final playerBackgroundSolid = storage.getValue<bool>(
      HiveBox.playerBackgroundSolidKey,
      defaultValue: false,
    );

    final rawPlayerStyle = storage.getNullable<String>(HiveBox.playerStyleKey);
    final playerStyle = switch (rawPlayerStyle) {
      'immersive' => PlayerStyle.immersive,
      'vinyl' => PlayerStyle.vinyl,
      _ => PlayerStyle.classic,
    };

    final floatingMiniPlayer = storage.getValue<bool>(
      HiveBox.floatingMiniPlayerKey,
      defaultValue: false,
    );

    final rawStartup = storage.getNullable<String>(
      HiveBox.startupDestinationKey,
    );
    final startupDestination = rawStartup == 'home' ? 'home' : 'library';

    final compactDensity = storage.getValue<bool>(
      HiveBox.compactDensityKey,
      defaultValue: false,
    );

    final reducedMotion = storage.getValue<bool>(
      HiveBox.reducedMotionKey,
      defaultValue: false,
    );

    return ThemeState(
      accentName: accent.name,
      themeMode: mode,
      amoledBlack: amoled,
      useDynamicColor: useDynamicColor,
      useArtworkColor: useArtworkColor && !useDynamicColor,
      customSeedColorValue: customSeedColorValue,
      playerBackgroundSolid: playerBackgroundSolid,
      playerStyle: playerStyle,
      floatingMiniPlayer: floatingMiniPlayer,
      startupDestination: startupDestination,
      compactDensity: compactDensity,
      reducedMotion: reducedMotion,
    );
  }
}
