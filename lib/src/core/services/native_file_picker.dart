import 'package:flutter/services.dart';

/// Result returned by [NativeFilePicker.pickTextFile].
class PickedTextFile {
  const PickedTextFile({required this.name, required this.content});

  final String name;
  final String content;
}

/// Lightweight Android `ACTION_OPEN_DOCUMENT` wrapper for reading UTF-8 text
/// files (`.m3u`, `.m3u8`, `.json`) without adding external plugin bloat.
class NativeFilePicker {
  static const MethodChannel _channel = MethodChannel(
    'com.sy.meloplay/file_picker',
  );

  static Future<PickedTextFile?> pickTextFile({int? maxBytes}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'pickTextFile',
      maxBytes == null ? null : {'maxBytes': maxBytes},
    );
    if (result == null) return null;
    final content = result['content'] as String?;
    if (content == null || content.isEmpty) return null;
    return PickedTextFile(
      name: (result['name'] as String?) ?? '',
      content: content,
    );
  }
}
