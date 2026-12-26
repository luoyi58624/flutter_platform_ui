import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  testWidgets('可见行排序/固定/展开和列重排不打断行内编辑器身份、组字与焦点', (tester) async {
    final focus = FocusNode();
    final controller = TableController(
      rowKey: 'id',
      data: [
        for (var i = 1; i <= 3; i++) {'id': i, 'name': 'row $i'},
      ],
      columns: [
        TableColumn(type: .expanded, slotBuilder: (_, _) => SizedBox(height: 20)),
        TableColumn(prop: 'id', title: 'ID', width: 60, sort: true),
        TableColumn(
          prop: 'name',
          title: 'Name',
          width: 140,
          slotBuilder: (_, cell) =>
              cell.rowKey == 1 ? Input(value: 'draft', focusNode: focus, style: Style(height: 28)) : cell.value,
        ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(Div());
      controller.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: SizedBox(
            width: 320,
            child: Table(controller: controller, style: TableStyle(height: 220)),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    final editor = tester.state<InputState>(find.byType(Input));
    editor.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    await tester.pump();
    Future<void> verify() async {
      await tester.pumpAndSettle();
      expect(tester.state<InputState>(find.byType(Input)), same(editor));
      expect(editor.isComposing, true);
      expect(focus.hasPrimaryFocus, true);
      expect(tester.testTextInput.hasAnyClients, true);
    }

    controller.sort('id', ascending: false);
    await verify();
    controller.moveColumnTo('name', 1);
    await verify();
    controller.expand(controller.data.first);
    await verify();
    controller.collapse(controller.data.first);
    await verify();
    controller.pinnedRowKeys = [1];
    await verify();
    controller.data = [
      for (final row in controller.data) {...row},
    ];
    await verify();
    expect(tester.takeException(), isNull);
  });
}
