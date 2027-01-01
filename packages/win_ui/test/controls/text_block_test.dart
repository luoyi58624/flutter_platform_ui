import 'package:core_widgets/cores.dart' as core show SelectionArea, Text;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  testWidgets('只读文本拖选并跨行全选，不创建键盘编辑会话，复用控制器后不复制旧文字', (t) async {
    final selection = SelectionController();
    addTearDown(selection.dispose);
    Widget body(String text, {bool selectable = true}) {
      Components.instance = const WinComponents();
      return App(
        child: WidgetsApp(
          color: const Color(0xff0078d4),
          builder: (context, _) => Center(
            child: core.SelectionArea(
              enabled: selectable,
              controller: selectable ? selection : null,
              child: core.Text(text, style: const .new(fontSize: 20, lineHeight: 1)),
            ),
          ),
        ),
      );
    }

    await t.pumpWidget(body('abcdef\n123456'));
    await t.pumpAndSettle();
    final bounds = t.getRect(find.byType(core.Text));
    final firstLine = bounds.topLeft + Offset(1, bounds.height / 4);
    final mouse = await t.startGesture(firstLine, kind: PointerDeviceKind.mouse);
    await mouse.moveTo(firstLine + Offset(bounds.width / 2, 0));
    await t.pumpAndSettle();
    await mouse.up();
    await t.pumpAndSettle();
    expect(selection.text, 'abc', reason: '文字块 $bounds');
    selection.selectAll();
    await t.pump();
    expect(selection.text, 'abcdef\n123456');
    selection.clear();
    await t.pump();
    expect(selection.hasSelection, false);
    expect(t.testTextInput.hasAnyClients, false);
    await t.pumpWidget(body('new', selectable: false));
    await t.pump();
    selection.selectAll();
    expect(selection.text, isNull);
    await t.pumpWidget(body('new'));
    await t.pumpAndSettle();
    selection.selectAll();
    expect(selection.text, 'new');
  });
}
