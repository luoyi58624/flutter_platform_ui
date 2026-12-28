import 'package:win_example/src/ui.dart';

/// 记事本的文本快照。编辑区统一以 LF 计偏移，写回文件时还原原有换行约定。
class PlainText {
  PlainText(this.original)
    : text = normalize(original),
      windows = original.contains('\r\n') || !original.contains('\n');

  final String original, text;
  final bool windows;

  static String normalize(String text) => text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  String encode(String content) {
    if (content == text) return original;
    final body = normalize(content);
    return windows ? body.replaceAll('\n', '\r\n') : body;
  }

  /// 仅当文本改变才重建行索引。移动光标时二分查找行起点，列按可见字符而不是 UTF-16 计数。
  String _indexed = '';
  final List<int> _starts = [0];
  int index(String body) {
    if (_indexed != body) {
      _indexed = body;
      _starts.length = 1;
      var cursor = body.indexOf('\n');
      while (cursor >= 0) {
        _starts.add(cursor + 1);
        cursor = body.indexOf('\n', cursor + 1);
      }
    }
    return _starts.length;
  }

  int lineStart(String body, int line) {
    final length = index(body);
    if (line < 1 || line > length) throw RangeError.range(line, 1, length);
    return _starts[line - 1];
  }

  (int, int) position(String body, int offset) {
    var lo = 0, hi = index(body);
    final end = offset.clamp(0, body.length);
    while (lo + 1 < hi) {
      final mid = (lo + hi) ~/ 2;
      if (_starts[mid] <= end) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + 1, body.substring(_starts[lo], end).characters.length + 1);
  }
}
