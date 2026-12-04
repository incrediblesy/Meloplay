import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Lightweight, privacy-first local error logger with bounded ring-buffer
/// storage and global Flutter/platform uncaught error hooks.
class ErrorLogger {
  ErrorLogger({Directory? logDirectory, this.maxEntries = 200})
    : _logDirectory = logDirectory ?? Directory.systemTemp;

  static final ErrorLogger instance = ErrorLogger();

  final Directory _logDirectory;
  final int maxEntries;
  final ListQueue<String> _entries = ListQueue<String>();
  Future<void> _writeChain = Future<void>.value();

  File get logFile => File('${_logDirectory.path}/meloplay_errors.log');

  List<String> get entries => List.unmodifiable(_entries);

  /// Attaches global handlers for Flutter framework and platform/async errors.
  void installGlobalHandlers() {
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
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? context,
  }) {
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

    if (_entries.length >= maxEntries) {
      _entries.removeFirst();
    }
    _entries.addLast(entry);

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

  Future<void> clear() async {
    _entries.clear();
    _writeChain = _writeChain.then((_) async {
      try {
        if (await logFile.exists()) {
          await logFile.delete();
        }
      } catch (_) {}
    });
    return _writeChain;
  }
}
