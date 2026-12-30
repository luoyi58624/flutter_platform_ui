import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

/// 仅用于画廊的 Dart 示例。保留源文，不解析符号表或改变字体、字号和行距。
abstract final class DartHighlight {
  // 只在当前位置匹配有界的词头、标识符和数字。引号和块注释另行向前扫描，
  // 避免整段正则在未闭合的字符串、注释或多层插值上回溯。
  static final _token = RegExp(
    r'''//[^\r\n]*|/\*|r?['"]|[{}]|[a-zA-Z_$][\w$]*|'''
    r'0[xX][\da-fA-F][\da-fA-F_]*|(?:\d[\d_]*(?:\.\d[\d_]*)?|\.\d[\d_]*)(?:[eE][+-]?\d[\d_]*)?',
  );
  static final _type = RegExp(r'^_*[A-Z]');
  static final _number = RegExp(r'^[\d.]');
  static final _keywords =
      ('abstract as assert async await base break case catch class const continue covariant '
              'default deferred do else enum export extends extension external factory final finally for get hide if '
              'implements import in interface is late library mixin new of on operator part required rethrow return '
              'sealed set show static super switch sync this throw try typedef var void when while with yield')
          .split(' ')
          .toSet();

  /// 返回可直接用于 Text.rich 的片段；普通文本沿用代码块的前景色。
  static List<TextSpan> spans(String source, {required bool dark}) {
    final comment = Style.toTextStyle(.new(color: .new(dark ? 0xff9da7ba : 0xff5d687a)));
    final keyword = Style.toTextStyle(.new(color: .new(dark ? 0xffc8a7f4 : 0xff6c3899)));
    final type = Style.toTextStyle(.new(color: .new(dark ? 0xff8ac3f6 : 0xff165989)));
    final string = Style.toTextStyle(.new(color: .new(dark ? 0xff92d5b0 : 0xff176847)));
    final literal = Style.toTextStyle(.new(color: .new(dark ? 0xfff2b58b : 0xff954517)));
    final result = <TextSpan>[];
    final braces = <String?>[];
    var cursor = 0;
    var plain = 0;

    // 插值表达式允许出现与外层相同的引号，例如表格的 cell.row['name']。
    // 记下恢复字符串所需的分隔符；表达式内的普通花括号由 null 占位。
    void readString(String quote, {bool raw = false}) {
      while (cursor < source.length) {
        if (source.startsWith(quote, cursor)) {
          cursor += quote.length;
          return;
        }
        final char = source[cursor];
        if (quote.length == 1 && (char == '\r' || char == '\n')) return;
        cursor++;
        if (raw) continue;
        if (char == '\\' && cursor < source.length) {
          cursor++;
        } else if (char == r'$' && source.startsWith('{', cursor)) {
          cursor++;
          braces.add(quote);
          return;
        }
      }
    }

    while (cursor < source.length) {
      final match = _token.matchAsPrefix(source, cursor);
      if (match == null) {
        cursor++;
        continue;
      }
      final start = cursor;
      cursor = match.end;
      final word = match[0]!;
      var style = comment;
      if (word.startsWith('/')) {
        if (word == '/*') {
          var depth = 1;
          while (cursor < source.length && depth > 0) {
            if (source.startsWith('/*', cursor)) {
              depth++;
              cursor += 2;
            } else if (source.startsWith('*/', cursor)) {
              depth--;
              cursor += 2;
            } else {
              cursor++;
            }
          }
        }
      } else if (word == '{') {
        if (braces.isNotEmpty) braces.add(null);
        continue;
      } else if (word == '}') {
        if (braces.isEmpty) continue;
        final quote = braces.removeLast();
        if (quote == null) continue;
        readString(quote);
        style = string;
      } else if (word.endsWith("'") || word.endsWith('"')) {
        var quote = word[word.length - 1];
        if (source.startsWith(quote * 2, cursor)) {
          quote *= 3;
          cursor += 2;
        }
        readString(quote, raw: word.length == 2);
        style = string;
      } else if (_keywords.contains(word)) {
        // 画廊里常见的 Div.of、AndroidMessage.show、.base 和 required: 都是成员或参数。
        if (start > 0 && source[start - 1] == '.') continue;
        if (word != 'default' && source.startsWith(':', cursor)) continue;
        style = keyword;
      } else if (_number.hasMatch(word) || const {'true', 'false', 'null'}.contains(word)) {
        style = literal;
      } else if (_type.hasMatch(word) || const {'bool', 'int', 'double', 'num', 'dynamic'}.contains(word)) {
        style = type;
      } else {
        continue;
      }
      if (plain < start) result.add(TextSpan(text: source.substring(plain, start)));
      result.add(TextSpan(text: source.substring(start, cursor), style: style));
      plain = cursor;
    }
    if (plain < source.length) result.add(TextSpan(text: source.substring(plain)));
    return result;
  }
}
