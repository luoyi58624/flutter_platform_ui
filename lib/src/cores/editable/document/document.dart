import 'package:flutter/services.dart' show TextRange;

/// 编辑内核读写正文的文档接口，偏移按 UTF-16 计，只有 `\n` 视为换行。
///
/// 两套编辑器各有实现：普通文本用平铺字符串加换行偏移表，大文本用分段树。
/// 实现只负责存储与按行定位，选区、撤销与输入规则由 EditBuffer 处理。
abstract class EditableDocument {
  /// 子类构造。
  const EditableDocument();

  /// 正文长度。
  int get length;

  /// 换行符数量。
  int get breakCount;

  /// 全文；分段实现会拼接并缓存，到下一次修改前有效。
  String get text;

  /// 第 [index] 个换行符的偏移。
  int offsetOfBreak(int index);

  /// [offset] 之前的换行符数量，即所在逻辑行。
  int breaksBefore(int offset);

  /// 读取指定范围。
  String slice(int start, int end);

  /// 把 `[start, end)` 换成 [text]，返回插入的换行符数量。
  ///
  /// [firstLine]、[lastLine] 是替换前 start、end 所在的逻辑行，由调用方事先算好。
  int replace(int start, int end, String text, {required int firstLine, required int lastLine});

  /// 按存储分段把全文写进 [sink]，不拼接整篇字符串。
  void writeTo(StringSink sink);

  /// 逻辑行数，空文本也保留一行。
  int get lineCount => breakCount + 1;

  /// 逻辑行的范围，不含换行符。
  TextRange lineRange(int line) {
    RangeError.checkValueInInterval(line, 0, lineCount - 1, 'line');
    return TextRange(
      start: line == 0 ? 0 : offsetOfBreak(line - 1) + 1,
      end: line < breakCount ? offsetOfBreak(line) : length,
    );
  }

  /// 一行的文字，不含换行符。
  String lineText(int line) {
    final range = lineRange(line);
    return slice(range.start, range.end);
  }

  /// 指定偏移所在的逻辑行。
  int lineAtOffset(int offset) => breaksBefore(offset);
}

/// [text] 中每个换行符的偏移，加上 [base]。
List<int> editableBreakOffsets(String text, [int base = 0]) {
  final result = <int>[];
  for (var index = text.indexOf('\n'); index >= 0; index = text.indexOf('\n', index + 1)) {
    result.add(base + index);
  }
  return result;
}

/// 有序表里第一个不小于 [target] 的下标。
int editableLowerBound(List<int> values, int target, [int low = 0, int? end]) {
  var high = end ?? values.length;
  while (low < high) {
    final middle = (low + high) >> 1;
    if (values[middle] < target) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}
