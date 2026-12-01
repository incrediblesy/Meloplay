import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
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
      emit(state.copyWith(accentName: accent.name));
    });

    on<ToggleAmoledBlack>((event, emit) async {
      await _storage.setValue(HiveBox.amoledBlackKey, event.enabled);
      emit(state.copyWith(amoledBlack: event.enabled));
    });

    on<ToggleDynamicColor>((event, emit) async {
      await _storage.setValue(HiveBox.dynamicColorKey, event.enabled);
      emit(state.copyWith(useDynamicColor: event.enabled));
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

    return ThemeState(
      accentName: accent.name,
      themeMode: mode,
      amoledBlack: amoled,
      useDynamicColor: useDynamicColor,
    );
  }
}
