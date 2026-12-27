import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  final name = find.byType(M2Input);
  final count = find.byType(M2InputNumber);
  final save = find.byWidgetPredicate((w) => w is M2Button && w.child == '保存');
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<GlobalKey> open(WidgetTester tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('table'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    final arrow = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '行详情 1');
    await tester.tapAt(tester.getCenter(arrow));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-3')));
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(name).focused, isTrue);
    return key;
  }

  testWidgets('旋转且键盘抬起时逐项纠正姓名和待办；输入框、错误和提交键均可见', (tester) async {
    final key = await open(tester);
    final data = tester.widget<M2Table>(find.byType(M2Table)).controller;
    final editor = tester.state<InputState>(name);
    final pending = tester.state<InputNumberState>(count);
    expect(label('*'), findsNWidgets(2));
    final body = find.descendant(of: find.byType(M2Dialog), matching: find.byType(Scroll)).first;
    void visible(Finder target) {
      final bounds = tester.getRect(body);
      final rect = tester.getRect(target);
      expect(rect.top, greaterThanOrEqualTo(bounds.top - .01));
      expect(rect.bottom, lessThanOrEqualTo(bounds.bottom + .01));
      expect(tester.getRect(save).top, greaterThanOrEqualTo(bounds.bottom));
      expect(
        tester.getRect(save).bottom,
        lessThanOrEqualTo(tester.view.physicalSize.height - tester.view.viewInsets.bottom),
      );
      expect(save.hitTestable(), findsOneWidget);
    }

    void compose(String text) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
          composing: TextRange(start: 0, end: text.length),
        ),
      );
    }

    compose('   ');
    await tester.pump();
    expect(editor.isComposing, isTrue);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(editor.isComposing, isFalse);
    expect(label('请输入姓名'), findsOneWidget);
    await tester.tapAt(tester.getCenter(count));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    visible(count);
    tester.view.physicalSize = const Size(760, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 154);
    await tester.pumpAndSettle();
    expect(tester.state<InputNumberState>(count), same(pending));
    expect(pending.focused, isTrue);
    visible(count);
    visible(label('待办数'));
    await Evidence.save(tester, key, 'dlg-landscape-count');
    tester.testTextInput.enterText('');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tester.state<InputState>(name), same(editor));
    expect(editor.focused, isTrue);
    visible(name);
    visible(label('请输入姓名'));
    expect(data.rowByKey(3)!['name'], '周言');
    await Evidence.save(tester, key, 'dlg-landscape-error');

    tester.view.physicalSize = const Size(320, 760);
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    visible(label('姓名'));
    visible(name);
    visible(label('请输入姓名'));
    await Evidence.save(tester, key, 'dlg-portrait-error');
    compose('周明');
    await tester.pumpAndSettle();
    expect(editor.isComposing, isTrue);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(pending.focused, isTrue);
    visible(count);
    visible(label('请输入待办数'));
    expect(label('请输入姓名'), findsNothing);
    await Evidence.save(tester, key, 'dlg-count-error');
    tester.testTextInput.enterText('7');
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('-');
    await tester.pumpAndSettle();
    expect(tester.widget<M2Form>(find.byType(M2Form)).model['pending'], 7);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(pending.focused, isTrue);
    visible(label('请输入待办数'));
    expect(data.rowByKey(3)!['pending'], 8);
    tester.testTextInput.enterText('100');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    visible(label('请输入 0 至 99 的整数'));
    expect(data.rowByKey(3)!['pending'], 8);
    await Evidence.save(tester, key, 'dlg-count-range');
    tester.testTextInput.enterText('8.5');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(pending.focused, isTrue);
    expect(pending.text, '8.5');
    expect(data.rowByKey(3)!['pending'], 8);
    visible(label('请输入 0 至 99 的整数'));
    await Evidence.save(tester, key, 'dlg-count-fraction');
    compose('9');
    await tester.pumpAndSettle();
    expect(pending.isComposing, isTrue);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(M2Dialog), findsNothing);
    expect(data.rowByKey(3)!['name'], '周明');
    expect(data.rowByKey(3)!['pending'], 9);
    expect(tester.takeException(), isNull);
  });

  testWidgets('键盘打开项目角色，按住 Escape 仅收起选项，再按一次取消编辑', (tester) async {
    final key = await open(tester);
    final data = tester.widget<M2Table>(find.byType(M2Table)).controller;
    final option = find.byKey(const ValueKey('测试工程师'));
    tester.testTextInput.enterText('临时姓名');
    await tester.pumpAndSettle();
    // 姓名输入框 → 清除按钮 → 项目角色。
    for (final key in [LogicalKeyboardKey.tab, LogicalKeyboardKey.tab, LogicalKeyboardKey.enter]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(option, findsOneWidget);
    final focus = FocusManager.instance.primaryFocus;
    await Evidence.save(tester, key, 'dlg-role');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(option, findsNothing);
    expect(find.byType(M2Dialog), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, same(focus));
    expect(tester.state<InputState>(name).text, '临时姓名');
    await Evidence.save(tester, key, 'dlg-role-return');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(M2Dialog), findsNothing);
    expect(data.rowByKey(3)!['name'], '周言');
    expect(data.rowByKey(3)!['role'], '客户端开发');
    expect(tester.takeException(), isNull);
  });
}
