import 'package:material_ui/material_ui.dart';

/// Shared motion durations that collapse to zero when animations are disabled.
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 100);
  static const Duration standard = Duration(milliseconds: 180);
  static const Duration emphasized = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 320);

  static bool enabled(BuildContext context) =>
      !MediaQuery.disableAnimationsOf(context);

  static Duration resolve(BuildContext context, Duration duration) =>
      enabled(context) ? duration : Duration.zero;

  static Duration fastOf(BuildContext context) => resolve(context, fast);
  static Duration standardOf(BuildContext context) =>
      resolve(context, standard);
  static Duration emphasizedOf(BuildContext context) =>
      resolve(context, emphasized);
  static Duration slowOf(BuildContext context) => resolve(context, slow);
}
