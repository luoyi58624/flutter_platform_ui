import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/projects.dart';
import 'package:win_ui/win_ui.dart';

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  Finder at(String name) => find.byKey(Key(name));
  final search = at('search');
  Future<void> scrollDown(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -450));
    await t.pumpAndSettle();
  }

  Future<void> key(WidgetTester t, LogicalKeyboardKey key, {LogicalKeyboardKey? modifier}) async {
    if (modifier != null) await t.sendKeyDownEvent(modifier);
    await t.sendKeyEvent(key);
    if (modifier != null) await t.sendKeyUpEvent(modifier);
    await t.pumpAndSettle();
  }

  void selected(WidgetTester t, String name) {
    final row = find.descendant(of: at(name), matching: find.byType(WinListItem));
    expect(row.hitTestable(), findsOneWidget);
    expect(t.widget<WinListItem>(row).selected, isTrue);
  }

  for (final aero in [true, false]) {
    final skin = aero ? 'Win7' : 'Win10';
    final app = ProjectExample(win7: aero, dark: !aero);
    testWidgets('$skin 滚动到底后筛选与点按清空，新选中项在视口内且与删除目标一致', (t) async {
      await Evidence.mount(t, app, const Size(320, 345), scale: 1.6);
      await scrollDown(t);
      expect(at('设计资料').hitTestable(), findsNothing);
      await t.tap(search);
      await t.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus!;
      t.testTextInput.enterText('x');
      await t.pumpAndSettle();
      selected(t, '项目计划书.docx');
      expect(focus.hasPrimaryFocus, isTrue);
      await scrollDown(t);
      expect(at('项目计划书.docx').hitTestable(), findsNothing);
      await t.tapAt(t.getTopRight(search) + const Offset(-11, 18), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      selected(t, '设计资料');
      expect(t.state<InputState>(search).text, isEmpty);
      expect(focus.hasPrimaryFocus, isTrue);
      await key(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      await key(t, LogicalKeyboardKey.delete);
      expect(t.widget<Text>(at('status')).data, '已删除 设计资料');
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$skin 重新筛选后撤销末行删除，按恢复后的滚动范围显示目标', (t) async {
      await Evidence.mount(t, app, const Size(320, 345), scale: 1.6);
      await scrollDown(t);
      await t.tap(at('发布清单.docx'), kind: PointerDeviceKind.mouse);
      await t.pumpAndSettle();
      await key(t, LogicalKeyboardKey.contextMenu);
      await key(t, LogicalKeyboardKey.delete);
      expect(t.widget<Text>(at('status')).data, '已删除 发布清单.docx');
      await t.tap(search);
      await t.pumpAndSettle();
      t.testTextInput.enterText('设计');
      await t.pumpAndSettle();
      selected(t, '设计资料');
      await key(t, LogicalKeyboardKey.keyF, modifier: LogicalKeyboardKey.altLeft);
      await key(t, LogicalKeyboardKey.keyZ, modifier: LogicalKeyboardKey.controlLeft);
      await key(t, LogicalKeyboardKey.escape);
      selected(t, '发布清单.docx');
      expect(t.widget<Text>(at('count')).data, '12 个项目');
      expect(t.state<InputState>(search).text, isEmpty);
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$skin 两倍字号窄列：同名前缀保留编号和完整读屏标签，按扩展名筛选仍可操作', (t) async {
      await Evidence.mount(t, app, const Size(320, 560), scale: 2);
      await scrollDown(t);
      for (var i = 1; i <= 3; i++) {
        await t.tap(at('new'));
        await t.pumpAndSettle();
        await key(t, LogicalKeyboardKey.arrowDown);
        await key(t, LogicalKeyboardKey.arrowDown);
        await key(t, LogicalKeyboardKey.enter);
        selected(t, '新建文本文档 ($i).docx');
      }
      await t.tap(search);
      await t.pumpAndSettle();
      t.testTextInput.enterText('新建');
      await t.pumpAndSettle();
      for (var i = 1; i <= 3; i++) {
        final name = '新建文本文档 ($i).docx';
        final label = find.descendant(of: at(name), matching: find.text(' ($i)'));
        expect(label.hitTestable(), findsOneWidget);
        expect(t.renderObject<RenderParagraph>(label).didExceedMaxLines, isFalse);
        // 外层是右键菜单的语义容器，编号落在实际可激活的文件行节点。
        expect(t.getSemantics(label).label, contains(name));
      }
      const file = '新建文本文档 (2).docx';
      t.testTextInput.enterText('(2).docx');
      await t.pumpAndSettle();
      expect(t.widget<Text>(at('count')).data, '1 个项目');
      selected(t, file);
      t.view.physicalSize = const Size(920, 600);
      t.platformDispatcher.textScaleFactorTestValue = 1;
      await t.pumpAndSettle();
      expect(find.descendant(of: at(file), matching: find.text(file)), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: windows);

    testWidgets('$skin 软键盘弹出及转向时保留组字，空结果操作在可视区域内', (t) async {
      await Evidence.mount(t, app, const Size(320, 760), scale: 1.65);
      await t.tap(search);
      await t.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus!;
      final editor = t.state<InputState>(search);
      t.testTextInput.enterText('新搜索');
      await t.pumpAndSettle();
      const draft = TextEditingValue(
        text: '新搜索ci',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 3, end: 5),
      );
      t.testTextInput.updateEditingValue(draft);
      await t.pumpAndSettle();
      final all = find.byWidgetPredicate((w) => w is WinButton && w.child == '查看全部');
      for (final (size, bottom, scale) in const [
        (Size(320, 760), 420.0, 1.65),
        (Size(760, 320), 154.0, 1.65),
        (Size(320, 320), 184.0, 2.0),
      ]) {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        t.view.physicalSize = size;
        t.view.viewInsets = FakeViewPadding(bottom: bottom);
        await t.pumpAndSettle();
        expect(t.state<InputState>(search), same(editor));
        expect(focus.hasPrimaryFocus, isTrue);
        expect(editor.editingValue.value, draft);
        expect(t.testTextInput.hasAnyClients, isTrue);
        expect(all.hitTestable(), findsOneWidget);
        expect(t.getBottomLeft(all).dy, lessThanOrEqualTo(size.height - bottom));
        expect(t.getTopLeft(all).dy, greaterThan(t.getBottomLeft(search).dy));
      }
      t.testTextInput.enterText('新搜索词');
      await t.pumpAndSettle();
      await t.tap(all);
      await t.pumpAndSettle();
      expect(editor.text, isEmpty);
      selected(t, '设计资料');
      // 高度逐渐恢复时，不可因提前显示表头、状态栏而把首行挤出可点击区域。
      t.view.viewInsets = const FakeViewPadding(bottom: 100);
      await t.pumpAndSettle();
      selected(t, '设计资料');
      expect(t.getBottomLeft(at('设计资料')).dy, lessThanOrEqualTo(220));
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(t.widget<Text>(at('count')).data, '12 个项目');
      expect(t.takeException(), isNull);
    }, variant: windows);
  }
}
