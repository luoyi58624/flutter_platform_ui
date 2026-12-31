import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('Intl.Segmenter')
external JSFunction? get _constructor;

final _words = _constructor?.callAsConstructor<JSObject>(<JSString>[].toJS, {'granularity': 'word'}.jsify());

/// 用浏览器自身的词典查询 UTF-16 边界。旧浏览器继续用 Flutter 的结果。
(int, int)? wordAt(String text, int offset) {
  final segments = _words?.callMethod<JSObject>('segment'.toJS, text.toJS);
  final word = segments?.callMethod<JSObject?>('containing'.toJS, offset.toJS);
  if (word == null) return null;
  final start = (word['index'] as JSNumber).toDartInt;
  return (start, start + (word['segment'] as JSString).toDart.length);
}
