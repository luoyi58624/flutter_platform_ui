import 'document.dart';

/// 平铺文档：一个 String 加上换行偏移表，供短文本使用。
///
/// 修改时整体替换字符串、平移其后的换行偏移，代价随全文长度线性增长；
/// 输入框和文本域的文本很短，省去树结构的固定开销更划算。
final class FlatDocument extends EditableDocument {
  /// 以 [text] 为初始正文。
  FlatDocument(String text) : _text = text, _breaks = editableBreakOffsets(text);

  String _text;
  final List<int> _breaks;

  @override
  int get length => _text.length;

  @override
  int get breakCount => _breaks.length;

  @override
  String get text => _text;

  @override
  int offsetOfBreak(int index) => _breaks[index];

  @override
  int breaksBefore(int offset) {
    if (offset <= 0) return 0;
    if (offset >= length) return _breaks.length;
    return editableLowerBound(_breaks, offset);
  }

  @override
  String slice(int start, int end) {
    RangeError.checkValidRange(start, end, length);
    return _text.substring(start, end);
  }

  @override
  int replace(int start, int end, String text, {required int firstLine, required int lastLine}) {
    final inserted = editableBreakOffsets(text, start);
    _breaks.replaceRange(firstLine, lastLine, inserted);
    final delta = text.length - (end - start);
    if (delta != 0) {
      for (var index = firstLine + inserted.length; index < _breaks.length; index++) {
        _breaks[index] += delta;
      }
    }
    _text = _text.replaceRange(start, end, text);
    return inserted.length;
  }

  @override
  void writeTo(StringSink sink) => sink.write(_text);
}
