import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('ThemeBloc (P04)', () {
    test('migrates legacy compactDensity bool and persists all 4 player styles and presets', () async {
      final storage = FakeAppStorage();
      await storage.setValue(HiveBox.compactDensityKey, true);

      final bloc = ThemeBloc(storage: storage);
      expect(bloc.state.densityLevel, DensityLevel.compact);
      expect(bloc.state.compactDensity, isTrue);

      bloc.add(ChangePlayerStyle(PlayerStyle.minimal));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.playerStyle, PlayerStyle.minimal);
      expect(storage.getNullable<String>(HiveBox.playerStyleKey), 'minimal');

      bloc.add(ChangeDensityLevel(DensityLevel.spacious));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.densityLevel, DensityLevel.spacious);
      expect(bloc.state.compactDensity, isFalse);

      bloc.add(ApplyVisualStylePreset(VisualStylePreset.amoledMinimal));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.amoledBlack, isTrue);
      expect(bloc.state.playerBackgroundSolid, isTrue);
      expect(bloc.state.playerStyle, PlayerStyle.minimal);

      bloc.add(ResetAppearanceDefaults());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.amoledBlack, isFalse);
      expect(bloc.state.playerStyle, PlayerStyle.classic);
      expect(bloc.state.densityLevel, DensityLevel.comfortable);

      await bloc.close();
    });
  });
}
