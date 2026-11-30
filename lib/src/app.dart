import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/app_theme_data.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocaleCubit, Locale?>(
      builder: (context, locale) {
        return BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            final accent = AppAccents.byName(state.accentName);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Meloplay',
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                AppLocalizations.fallbackCupertinoDelegate,
              ],
              themeMode: state.themeMode,
              theme: AppThemeData.build(
                accent: accent,
                brightness: Brightness.light,
              ),
              darkTheme: AppThemeData.build(
                accent: accent,
                brightness: Brightness.dark,
                amoledBlack: state.amoledBlack,
              ),
              onGenerateRoute: AppRouter.generateRoute,
            );
          },
        );
      },
    );
  }
}
