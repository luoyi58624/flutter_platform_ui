import 'package:base_ui/base_ui.dart' show ElText;
import 'package:flutter_test/flutter_test.dart';

/// 在 ElText 的声明处查找文字，避免把内部渲染节点重复计入结果。
extension ElTextFinders on CommonFinders {
  Finder elText(String text, {bool skipOffstage = true}) => byWidgetPredicate(
    (widget) => widget is ElText && (widget.data ?? widget.textSpan?.toPlainText()) == text,
    description: 'ElText("$text")',
    skipOffstage: skipOffstage,
  );

  Finder elTextContaining(Pattern pattern, {bool skipOffstage = true}) => byWidgetPredicate(
    (widget) {
      if (widget is! ElText) return false;
      final text = widget.data ?? widget.textSpan?.toPlainText();
      return text is String && text.contains(pattern);
    },
    description: 'ElText containing $pattern',
    skipOffstage: skipOffstage,
  );
}
