import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Lightweight, privacy-first local error logger with bounded ring-buffer
/// storage and global Flutter/platform uncaught error hooks.
class ErrorLogger {
  ErrorLogger({
    Directory? logDirectory,
    this.maxEntries = 200,
    this.maxBytes = 256 * 1024,
  }) : _logDirectory = logDirectory ?? Directory.systemTemp;

  static final ErrorLogger instance = ErrorLogger();

  final Directory _logDirectory;
  final int maxEntries;
  final int maxBytes;
  final ListQueue<String> _entries = ListQueue<String>();
  Future<void> _writeChain = Future<void>.value();
  bool _handlersInstalled = false;
  int _totalChars = 0;

  static final RegExp _sensitivePathPattern = RegExp(
    r'/(?:storage/(?:emulated/\d+|[A-Za-z0-9._-]+)|sdcard|mnt/[^/\s]+|data/(?:user/\d+|data/[^/\s]+))/[^\s,\)\]]+',
    caseSensitive: false,
  );
  static final RegExp _sensitiveUriPattern = RegExp(
    r'(?:content|file)://[^\s,\)\]]+',
    caseSensitive: false,
  );
  static final RegExp _urlCredentialsPattern = RegExp(
    r'(https?://)[^/\s@]+@',
    caseSensitive: false,
  );
  static final RegExp _bearerTokenPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9._~+/-]+=*',
    caseSensitive: false,
  );

  /// Redacts local user storage paths, content/file URIs, and credentials
  /// before exporting diagnostic logs.
  static String redactSensitivePaths(String raw) => raw
      .replaceAll(_sensitivePathPattern, '<redacted-path>')
      .replaceAll(_sensitiveUriPattern, '<redacted-uri>')
      .replaceAllMapped(
        _urlCredentialsPattern,
        (m) => '${m.group(1)}<redacted-creds>@',
      )
      .replaceAll(_bearerTokenPattern, 'Bearer <redacted-token>');

  File get logFile => File('${_logDirectory.path}/meloplay_errors.log');

  List<String> get entries => List.unmodifiable(_entries);

  /// Attaches global handlers for Flutter framework and platform/async errors.
  void installGlobalHandlers() {
    if (_handlersInstalled) return;
    _handlersInstalled = true;
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      recordError(
        details.exception,
        details.stack,
        context: details.context?.toDescription() ?? 'FlutterError',
      );
      if (kDebugMode && previousOnError != null) {
        previousOnError(details);
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      recordError(error, stack, context: 'PlatformDispatcher');
      return true;
    };
  }

  /// Records an error into the in-memory ring buffer and flushes to disk.
  Future<void> recordError(Object error, StackTrace? stack, {String? context}) {
    final timestamp = DateTime.now().toIso8601String();
    final label = (context == null || context.isEmpty) ? 'Error' : context;
    final stackLines = (stack?.toString() ?? '')
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .take(8)
        .join('\n  ');
    final entry = stackLines.isEmpty
        ? '[$timestamp] [$label] $error'
        : '[$timestamp] [$label] $error\n  $stackLines';

    _entries.addLast(entry);
    _totalChars += entry.length + 1;
    while (_entries.length > maxEntries ||
        (_entries.length > 1 && _totalChars > maxBytes)) {
      final removed = _entries.removeFirst();
      _totalChars = (_totalChars - removed.length - 1).clamp(0, maxBytes * 4);
    }

    final snapshot = '${_entries.join('\n')}\n';
    _writeChain = _writeChain.then((_) async {
      try {
        await logFile.writeAsString(snapshot, flush: true);
      } catch (_) {
        // Never allow logging failures to crash the app.
      }
    });
    return _writeChain;
  }

  Future<String> readLog() async {
    await _writeChain;
    if (!await logFile.exists()) return '';
    return logFile.readAsString();
  }

  /// Reads the diagnostic log with user storage paths redacted for safe export.
  Future<String> readRedactedLog() async =>
      redactSensitivePaths(await readLog());

  Future<void> clear() async {
    _entries.clear();
    _totalChars = 0;
    _writeChain = _writeChain.then((_) async {
      try {
        if (await logFile.exists()) {
          await logFile.delete();
        }
      } catch (_) {
        // Logging must never recursively report a failure to delete old logs.
      }
    });
    return _writeChain;
  }
}
