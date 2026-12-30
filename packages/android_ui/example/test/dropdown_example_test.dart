import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart';

import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  final field = find.byWidgetPredicate((w) => w is AndroidInput && w.placeholder == '搜索开发技术');
  final clear = find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '清除');
  final active = find.byWidgetPredicate((w) => w is AndroidListTile && w.selected);
  Finder item(String text) => find.byWidgetPredicate((w) => w is AndroidListTile && w.title == text);

  Future<GlobalKey> mount(WidgetTester tester, {Size size = const Size(320, 760)}) async {
    final root = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('dropdown'), initialDark: true, initialRtl: true),
      size,
      scale: 1.5,
    );
    await Scroll.reveal(tester.element(field));
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    return root;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> undo(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await press(tester, LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  void compose(WidgetTester tester, String text, int start) {
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: TextRange(start: start, end: text.length),
      ),
    );
  }

  testWidgets('亮色搜索面板有投影无外框，与输入框等宽并保留首尾间距', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('dropdown')), const .new(1268, 684));
    await tester.tap(field);
    await tester.pumpAndSettle();
    final surface = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu);
    expect(tester.widget<Div>(surface).style!.border, isNull);
    final panel = tester.getRect(surface);
    final input = tester.getRect(field);
    expect(panel.left, input.left);
    expect(panel.right, input.right);
    expect(tester.getTopLeft(item('Flutter')).dy, panel.top + 8);
    expect(tester.getSize(item('Dart')).height, 48);
    expect(tester.getBottomRight(item('iOS')).dy, panel.bottom - 8);
  });

  testWidgets('自由检索：唯一匹配回车补全，多匹配须显式选择，Escape 和无结果不改原文', (tester) async {
    await mount(tester);
    final editor = tester.state<InputState>(field);
    for (final (query, chooseLast, result) in [
      ('ar', false, 'Dart'),
      ('D', false, 'D'),
      ('d', true, 'Android'),
      ('unknown', false, 'unknown'),
    ]) {
      if (!editor.focused) {
        await tester.tap(field);
        await tester.pumpAndSettle();
      }
      tester.testTextInput.enterText(query);
      if (chooseLast) await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.enter);
      expect(editor.text, result);
      expect(find.byType(AndroidListTile), findsNothing);
    }
    await tester.tap(field);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Dar');
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape);
    expect(editor.focused, isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(editor.text, 'Dar');
  });

  testWidgets('组字不抢回车，软键盘按当前查询提交，不误用上一次高亮', (tester) async {
    final root = await mount(tester);
    final editor = tester.state<InputState>(field);
    tester.testTextInput.enterText('D');
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(tester.widget<AndroidListTile>(active).title, 'Android');
    compose(tester, 'Dar', 1);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(tester.widget<AndroidListTile>(active).title, 'Android');
    await press(tester, LogicalKeyboardKey.enter);
    expect(editor.isComposing, isTrue);
    expect(editor.value, 'D');
    expect(editor.focused, isTrue);
    await Evidence.save(tester, root, 'm2-dropdown-composing');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(editor.isComposing, isFalse);
    expect(editor.value, 'Dart');
    expect(find.byType(AndroidListTile), findsNothing);
    await Evidence.save(tester, root, 'm2-dropdown-completed');
  });

  testWidgets('触摸候选与清除都能撤销回已确认查询，不复活拼音草稿或误开下拉', (tester) async {
    await mount(tester);
    final editor = tester.state<InputState>(field);
    tester.testTextInput.enterText('Da');
    compose(tester, 'Daji', 2);
    await tester.pumpAndSettle();
    await tester.tap(item('Dart'));
    await tester.pumpAndSettle();
    expect(editor.text, 'Dart');
    expect(editor.focused, isTrue);
    expect(find.byType(AndroidListTile), findsNothing);
    await undo(tester);
    expect(editor.text, 'Da');
    compose(tester, 'Daji', 2);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(editor.text, isEmpty);
    await undo(tester);
    expect(editor.text, 'Da');
    expect(editor.isComposing, isFalse);
    expect(item('Dart').hitTestable(), findsOneWidget);
  });

  testWidgets('横屏大字号滚到实际高亮项，保留可点选的编辑器与清除入口', (tester) async {
    final root = await mount(tester, size: const Size(550, 270));
    final editor = tester.state<InputState>(field);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(tester.widget<AndroidListTile>(active).title, 'iOS');
    expect(active.hitTestable(), findsOneWidget);
    expect(field.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(active).dy, lessThanOrEqualTo(tester.getTopLeft(field).dy));
    await Evidence.save(tester, root, 'm2-dropdown-last');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(item('Flutter').hitTestable(), findsOneWidget);
    compose(tester, 'hang', 0);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(editor.text, isEmpty);
    expect(editor.focused, isTrue);
  });
}
