import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

/// 只查找月历里的实际绘制文字、交互格与导航，不匹配外面的日期字段或对话框标题。
abstract final class CalendarProbe {
  static final panel = find.byKey(const ValueKey('month-calendar'));

  static Finder text(String value) => find.descendant(
    of: panel,
    matching: find.byWidgetPredicate((w) => w is Text && w.data == value, description: '月历文字 $value'),
  );

  static Finder cell(String value) => find
      .ancestor(
        of: text(value),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.selected != null),
      )
      .first;

  static Finder control(String tooltip) => find.descendant(
    of: panel,
    matching: find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == tooltip),
  );
}
