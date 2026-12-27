import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/large_editor.dart';
import 'package:example/src/pages/segment_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('大文本示例继承 Editable 接入分段文档并可编辑', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(400, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label('大文本编辑器')));
    await tester.tap(label('大文本编辑器'));
    await tester.pumpAndSettle();

    final editor = find.byType(SegmentEditable);
    expect(editor, findsOneWidget);
    final state = tester.state<EditableState>(editor);
    expect(state.debugBuffer.document, isA<SegmentDocument>());
    expect(state.debugBuffer.lineCount, 10000);
    expect(state.selection, const TextSelection.collapsed(offset: 0));
    expect(state.debugBuffer.getText(0, 8), '第 1 行 · ');

    // 编辑仍落在分段文档上，撤销也由继承来的编辑内核完成。
    state.insertText('【开头】');
    await tester.pump();
    expect(state.debugBuffer.getText(0, 6), '【开头】第 ');
    expect(state.debugBuffer.document, isA<SegmentDocument>());
    state.undo();
    await tester.pump();
    expect(state.debugBuffer.getText(0, 8), '第 1 行 · ');

    await tester.tap(label('回到开头'));
    await tester.pump();
    expect(state.selection, const TextSelection.collapsed(offset: 0));
  });
}
