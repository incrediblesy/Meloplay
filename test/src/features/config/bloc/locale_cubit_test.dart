import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('LocaleCubit & AppLocalizations', () {
    test('loads null by default and persists selected locale', () async {
      final storage = FakeAppStorage();
      final cubit = LocaleCubit(storage: storage);

      expect(cubit.state, isNull);

      await cubit.setLocale(const Locale('ru'));
      expect(cubit.state, const Locale('ru'));
      expect(storage.getNullable<String>(HiveBox.localeKey), 'ru');

      await cubit.setLocale(null);
      expect(cubit.state, isNull);
      expect(storage.getNullable<String>(HiveBox.localeKey), isNull);

      await cubit.close();
    });

    test('AppLocalizations translates keys for supported locales', () {
      expect(const AppLocalizations(Locale('en')).tr('songs'), 'Songs');
      expect(const AppLocalizations(Locale('ru')).tr('songs'), 'Треки');
      expect(const AppLocalizations(Locale('uz')).tr('songs'), 'Qo‘shiqlar');
      expect(const AppLocalizations(Locale('es')).tr('songs'), 'Canciones');
    });
  });
}
