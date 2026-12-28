import 'package:core_widgets/base_widgets.dart' show InputState;
import 'package:core_widgets/flutter_widgets.dart';

/// 每份文档一个 Windows 查找状态。输入和替换内容均为字面量；不将它们解释为表达式或模板。
/// 只保留最近一次查询的匹配器，不缓存全文、命中列表或编辑器实例。
class WinTextSearch {
  WinTextSearch({
    this.term = '',
    this.replacement = '',
    this.matchCase = false,
    this.wrap = true,
    this.reverse = false,
    this.wholeWord = false,
  });

  String term, replacement;
  bool matchCase, wrap, reverse, wholeWord;
  (String, bool, bool)? _key;
  late RegExp _compiled;

  RegExp get _pattern {
    final next = (term, matchCase, wholeWord);
    if (_key != next) {
      final literal = RegExp.escape(term);
      // 不能用 ASCII 的单词边界来判断中文、重音组合字符和带下划线的标识符。
      const word = r'[\p{L}\p{M}\p{N}_]';
      _compiled = RegExp(wholeWord ? '(?<!$word)$literal(?!$word)' : literal, caseSensitive: matchCase, unicode: true);
      _key = next;
    }
    return _compiled;
  }

  /// 当前选区是否恰好是完整命中。查找框内的修改不应让旧选区被误替换。
  bool selected(String body, TextSelection range) =>
      term.isNotEmpty &&
      range.isValid &&
      range.end <= body.length &&
      _pattern.matchAsPrefix(body, range.start)?.end == range.end;

  /// 从原文选区之后（反向时之前）查找，返回同一份原文的 UTF-16 坐标。
  TextSelection? next(String body, TextSelection from, {bool? backwards}) {
    if (term.isEmpty || body.isEmpty) return null;
    final back = backwards ?? reverse;
    final cursor = (back ? from.start : from.end).clamp(0, body.length);
    final pattern = _pattern;
    Match? found;
    if (back) {
      for (final m in pattern.allMatches(body)) {
        if (m.end > cursor) break;
        found = m;
      }
      if (found == null && wrap) found = pattern.allMatches(body).lastOrNull;
    } else {
      found = pattern.allMatches(body, cursor).firstOrNull;
      if (found == null && wrap && cursor > 0) found = pattern.firstMatch(body);
    }
    return found == null ? null : .new(baseOffset: found.start, extentOffset: found.end);
  }

  /// 在现有编辑器中定位并露出匹配结果。不夺取查找框焦点，也不打断中文组字。
  bool seek(InputState editor, {bool? backwards}) {
    if (!editor.mounted || editor.disabled || editor.isComposing || term.isEmpty) return false;
    final hit = next(editor.text, editor.selection, backwards: backwards);
    if (hit == null) return false;
    editor.setSelection(hit);
    editor.revealCaret();
    return true;
  }

  /// 一次返回替换后的纯文本及原文命中数。替换内容中的美元符号、反斜杠不需要转义。
  (String, int) replaceAll(String body) {
    if (term.isEmpty) return (body, 0);
    var count = 0;
    final result = body.replaceAllMapped(_pattern, (_) {
      count++;
      return replacement;
    });
    return (result, count);
  }
}
