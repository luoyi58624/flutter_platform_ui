import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter_test/flutter_test.dart';

/// 精确匹配内核排版的文字；单独处理富文本，不把语义标签或任意父盒的内容算作文字节点。
extension WinTextFinder on CommonFinders {
  Finder winText(Pattern text, {bool contains = false}) => byWidgetPredicate((widget) {
    if (widget is! Text) return false;
    final value = widget.textSpan?.toPlainText() ?? widget.data;
    return contains ? value is String && value.contains(text) : value == text;
  }, description: '内核文字「$text」');
}
