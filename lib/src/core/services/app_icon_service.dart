import 'package:flutter/services.dart';

enum AppIconVariant {
  defaultIcon('default', 'Violet'),
  midnight('midnight', 'Midnight'),
  emerald('emerald', 'Emerald'),
  sunset('sunset', 'Sunset');

  const AppIconVariant(this.id, this.label);

  final String id;
  final String label;

  static AppIconVariant fromId(String? id) {
    return AppIconVariant.values.firstWhere(
      (v) => v.id == id,
      orElse: () => AppIconVariant.defaultIcon,
    );
  }
}

/// Switches Android launcher icons via `<activity-alias>` in `MainActivity`.
class AppIconService {
  AppIconService._();

  static const MethodChannel _channel = MethodChannel(
    'com.sy.meloplay/app_icon',
  );

  static Future<AppIconVariant> getCurrentIcon() async {
    try {
      final id = await _channel.invokeMethod<String>('getIcon');
      return AppIconVariant.fromId(id);
    } catch (_) {
      return AppIconVariant.defaultIcon;
    }
  }

  /// Null when changing launcher aliases is unavailable on this device.
  static Future<AppIconVariant?> readBackupIcon() async {
    final id = await _channel.invokeMethod<String>('getBackupIcon');
    return id == null ? null : AppIconVariant.fromId(id);
  }

  static Future<bool> setIcon(AppIconVariant variant) async {
    try {
      final result = await _channel.invokeMethod<bool>('setIcon', {
        'icon': variant.id,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
