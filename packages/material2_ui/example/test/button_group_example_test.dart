import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/cores.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart' show ScrollScope, M2ButtonGroup;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  final reset = find.byKey(const Key('reset-invitation'));
  Text title(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('invitation-title')));
  // 外层热区与合并进来的文字可能匹配同一语义标签，操作外层热区。
  Finder action(String name) => find.bySemanticsLabel(name).first;

  Future<void> mount(WidgetTester tester, {bool narrow = false}) async {
    await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('button_group'), initialDark: narrow, initialRtl: narrow),
      narrow ? const Size(320, 760) : const Size(1240, 920),
      scale: narrow ? 1.5 : 1,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await ScrollScope.reveal(tester.element(target));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(target));
    await tester.pumpAndSettle();
  }

  testWidgets('桌面排版：对齐与多种样式可叠加，读屏与触摸同步到标题并可重置', (tester) async {
    await mount(tester);
    expect(title(tester).style!.textAlign, TextAlign.center);
    expect(title(tester).style!.fontWeight, FontWeight.bold);
    await tap(tester, action('居右'));
    await tap(tester, action('斜体'));
    final underline = tester.getSemantics(action('下划线'));
    underline.owner!.performAction(underline.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(title(tester).style!.textAlign, TextAlign.right);
    expect(title(tester).style!.fontStyle, FontStyle.italic);
    expect(title(tester).style!.textDecorationLine, TextDecoration.underline);
    await tap(tester, action('粗体'));
    expect(title(tester).style!.fontWeight, FontWeight.normal);
    expect(title(tester).style!.fontStyle, FontStyle.italic);
    await tap(tester, reset);
    expect(title(tester).style!.textAlign, TextAlign.center);
    expect(title(tester).style!.fontWeight, FontWeight.bold);
    expect(title(tester).style!.fontStyle, FontStyle.normal);
    expect(title(tester).style!.textDecorationLine, TextDecoration.none);
  });

  testWidgets('320 宽大字 RTL：竖向命令遵守上下限，禁用不响应，不重建无关的对齐组', (tester) async {
    await mount(tester, narrow: true);
    final group = find.byType(M2ButtonGroup<TextAlign>);
    final initial = tester.widget(group);
    final grow = action('放大标题');
    final shrink = action('缩小标题');
    expect(tester.widget<Text>(GalleryFind.text('4 月 12 日')).style!.direction, TextDirection.ltr);
    expect(tester.getCenter(grow).dy, lessThan(tester.getCenter(shrink).dy));
    for (var i = 0; i < 3; i++) {
      await tap(tester, grow);
    }
    expect(tester.getSemantics(grow).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(title(tester).style!.fontSize, 28);
    expect(GalleryFind.text('字号 28'), findsOneWidget);
    for (var i = 0; i < 7; i++) {
      await tap(tester, shrink);
    }
    expect(tester.getSemantics(shrink).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(title(tester).style!.fontSize, 16);
    expect(tester.widget(group), same(initial));
    await tap(tester, reset);
    expect(title(tester).style!.fontSize, 24);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL 键盘向左移焦后按空格松开才提交，标题实际改为右对齐', (tester) async {
    await mount(tester, narrow: true);
    await tap(tester, action('居中'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(title(tester).style!.textAlign, TextAlign.center);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(title(tester).style!.textAlign, TextAlign.right);
  });
}
