import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart' show Text;

/// 在 Text 的声明处查找文字，避免把内部渲染节点重复计入结果。
extension ElTextFinders on CommonFinders {
  Finder elText(String text, {bool skipOffstage = true}) => byWidgetPredicate(
    (widget) => widget is Text && (widget.data ?? widget.textSpan?.toPlainText()) == text,
    description: 'Text("$text")',
    skipOffstage: skipOffstage,
  );

  Finder elTextContaining(Pattern pattern, {bool skipOffstage = true}) => byWidgetPredicate(
    (widget) {
      if (widget is! Text) return false;
      final text = widget.data ?? widget.textSpan?.toPlainText();
      return text is String && text.contains(pattern);
    },
    description: 'Text containing $pattern',
    skipOffstage: skipOffstage,
  );
}
