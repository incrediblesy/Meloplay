import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

const int metadataReadBudgetBytes = 2 * 1024 * 1024;

/// Random-access byte source used for bounded container parsing.
abstract interface class SeekableByteSource {
  int get length;
  int get bytesRead;
  Future<Uint8List> readAt(int offset, int count);
}

class FileSeekableByteSource implements SeekableByteSource {
  FileSeekableByteSource(this._file, this.length);

  final RandomAccessFile _file;

  @override
  final int length;

  int _bytesRead = 0;

  @override
  int get bytesRead => _bytesRead;

  @override
  Future<Uint8List> readAt(int offset, int count) async {
    if (offset < 0 || count <= 0 || offset >= length) {
      return Uint8List(0);
    }
    final clamped = math.min(count, length - offset);
    if (_bytesRead + clamped > metadataReadBudgetBytes) {
      throw const FormatException('Metadata read budget exceeded');
    }
    await _file.setPosition(offset);
    final data = await _file.read(clamped);
    _bytesRead += data.length;
    return data;
  }
}

/// In-memory source for parser tests and instrumented reads.
@visibleForTesting
class InMemoryByteSource implements SeekableByteSource {
  InMemoryByteSource(this._bytes);

  final Uint8List _bytes;
  int _bytesRead = 0;

  @override
  int get length => _bytes.length;

  @override
  int get bytesRead => _bytesRead;

  @override
  Future<Uint8List> readAt(int offset, int count) async {
    if (offset < 0 || count <= 0 || offset >= _bytes.length) {
      return Uint8List(0);
    }
    final clamped = math.min(count, _bytes.length - offset);
    if (_bytesRead + clamped > metadataReadBudgetBytes) {
      throw const FormatException('Metadata read budget exceeded');
    }
    _bytesRead += clamped;
    return Uint8List.sublistView(_bytes, offset, offset + clamped);
  }
}
