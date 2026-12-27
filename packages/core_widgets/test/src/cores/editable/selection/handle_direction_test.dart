import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_test_app.dart';
import '../../selection/support/components.dart';
import '../support/selection_probe.dart';

void main() {
  final handles = find.byKey(const ValueKey('selection-handle-visual'));
  const mobile = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

  Future<EditorProbe> mount(WidgetTester tester, TextDirection direction, String text) async {
    final editor = EditorProbe(text: text);
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: ComponentProvider(
          components: const TestSelectionComponents(SelectionStyle()),
          child: Center(
            child: SizedBox(
              width: 320,
              height: 120,
              child: editor.editor(
                enabledSelectionToolbar: false,
                style: EditingStyle(style: Style(direction: direction, fontSize: 16)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPressAt(editor.state.rectAtOffset(2, global: true)!.center);
    await tester.pumpAndSettle();
    expect(handles, findsNWidgets(2));
    return editor;
  }

  testWidgets('同一行按实际字形方向摆放手柄，反向选择和段落方向都不应让两端重叠', (tester) async {
    for (final (direction, text) in [
      (TextDirection.rtl, 'abcde'),
      (TextDirection.ltr, 'אבגדה'),
      (TextDirection.rtl, 'א abcde ב'),
      (TextDirection.ltr, 'a אבגדה b'),
    ]) {
      final editor = await mount(tester, direction, text);
      final offset = text.contains(' ') ? 3 : 1;
      final a = editor.state.rectAtOffset(offset, global: true)!.bottomCenter;
      final b = editor.state.rectAtOffset(offset + 1, global: true)!.bottomCenter;
      expect(a.dx, isNot(b.dx));
      for (final reversed in [false, true]) {
        final selection = TextSelection(
          baseOffset: offset + (reversed ? 1 : 0),
          extentOffset: offset + (reversed ? 0 : 1),
        );
        editor.setSelection(selection);
        await tester.pumpAndSettle();
        expect(editor.selection, selection);
        final left = tester.getRect(handles.at(a.dx < b.dx ? 0 : 1));
        final right = tester.getRect(handles.at(a.dx < b.dx ? 1 : 0));
        expect(left.center.dx, lessThan(right.center.dx), reason: '$text $selection');
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          expect(left.width, 12);
          expect(left.top, lessThan(right.top));
          expect(left.bottom, closeTo(a.dy, 1));
          expect(right.bottom, closeTo(b.dy + 10.5, 1));
        } else {
          expect(left.right, closeTo(a.dx < b.dx ? a.dx : b.dx, 1.1));
          expect(right.left, closeTo(a.dx < b.dx ? b.dx : a.dx, 1.1));
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  }, variant: mobile);

  testWidgets('跨行维持段落方向，折叠后仅显示光标手柄', (tester) async {
    final editor = await mount(tester, TextDirection.ltr, 'abcdef\nghijkl');
    editor.setSelection(const TextSelection(baseOffset: 4, extentOffset: 8));
    await tester.pumpAndSettle();
    final start = editor.state.rectAtOffset(4, global: true)!.bottomCenter;
    final end = editor.state.rectAtOffset(8, global: true)!.bottomCenter;
    expect(start.dx, greaterThan(end.dx));
    expect(start.dy, lessThan(end.dy));
    expect(tester.getRect(handles.first).right, closeTo(start.dx, 1.1));
    expect(tester.getRect(handles.last).left, closeTo(end.dx, 1.1));
    await tester.tapAt(editor.state.rectAtOffset(1, global: true)!.center);
    await tester.pumpAndSettle();
    expect(editor.selection.isCollapsed, isTrue);
    expect(handles, findsOneWidget);
    final caret = editor.state.rectAtOffset(editor.selection.extentOffset, global: true)!;
    expect(tester.getRect(handles).topCenter.dx, closeTo(caret.center.dx, 1.1));
  }, variant: TargetPlatformVariant.only(.android));
}
