import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Flutter 精简版 ICU 可能只识别单字。系统词典不可用时保留引擎边界。
(int, int)? wordAt(String text, int offset) => _lookup?.call(text, offset);

final _lookup = _systemWords();

/// 只绑定一次，迭代器及 UTF-16 缓冲区仅在本次查询内有效。
(int, int)? Function(String, int)? _systemWords() {
  if (!Platform.isWindows) return null;
  final root = Platform.environment['SystemRoot'];
  if (root == null) return null;
  try {
    final icu = DynamicLibrary.open('$root\\System32\\icu.dll');
    final open = icu
        .lookupFunction<
          Pointer<Void> Function(Int32, Pointer<Utf8>, Pointer<Utf16>, Int32, Pointer<Int32>),
          Pointer<Void> Function(int, Pointer<Utf8>, Pointer<Utf16>, int, Pointer<Int32>)
        >('ubrk_open');
    final close = icu.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>('ubrk_close');
    final next = icu.lookupFunction<Int32 Function(Pointer<Void>, Int32), int Function(Pointer<Void>, int)>(
      'ubrk_following',
    );
    final previous = icu.lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>('ubrk_previous');
    return (text, offset) => using((arena) {
      final status = arena<Int32>();
      final words = open(1 /* UBRK_WORD */, nullptr, text.toNativeUtf16(allocator: arena), text.length, status);
      if (words == nullptr) return null;
      try {
        if (status.value > 0) return null;
        final end = next(words, offset);
        return (previous(words), end);
      } finally {
        close(words);
      }
    });
  } on ArgumentError {
    return null;
  }
}
