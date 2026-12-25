import 'package:material_ui/material_ui.dart';

/// Composition-root dependency scope. The app supplies a resolver backed by
/// the service locator while presentation/widgets resolve optional services
/// through this inherited boundary instead of importing app composition.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.resolve, required super.child});

  final Object? Function(Type type) resolve;

  static AppScope? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>();

  static T? maybe<T>(BuildContext context) {
    final scope = read(context);
    if (scope == null) return null;
    final value = scope.resolve(T);
    return value is T ? value : null;
  }

  static T require<T>(BuildContext context) {
    final value = maybe<T>(context);
    if (value == null) {
      throw StateError('Required dependency $T is not registered.');
    }
    return value;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
