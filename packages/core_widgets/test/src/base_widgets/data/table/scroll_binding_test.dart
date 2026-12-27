import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();

  testWidgets('独立根表格可排序和双轴拖动正文，拖行高手柄不带动正文', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      rowResizable: true,
      data: [
        for (var id = 30; id > 0; id--) {'id': id, 'name': 'Row $id'},
      ],
      columns: const [
        TableColumn(title: 'ID', prop: 'id', width: 200, sort: true),
        TableColumn(title: 'Name', prop: 'name', width: 400),
      ],
    );
    addTearDown(controller.dispose);
    final table = Div(
      style: const Style(fontSize: 14),
      child: Table(controller: controller),
    );
    await tester.pumpWidget(
      EventEngin.root(
        child: MediaQuery(
          data: const MediaQueryData(size: Size(320, 240)),
          child: Directionality(
            textDirection: .ltr,
            child: TestFrame(child: TestBox(width: 320, height: 240, child: table)),
          ),
        ),
      ),
    );
    final heading = find.byWidgetPredicate((w) => w is Div && w.child == 'ID');
    await tester.tapAt(tester.getCenter(heading));
    await tester.pump();
    expect(controller.sortedRows(controller.data).first['id'], 1);

    final viewport = find.byType(TwoAxisScroll);
    final axes = tester.widget<TwoAxisScroll>(viewport);
    expect(axes.viewportPlacesScrollbars, isTrue);
    final x = axes.horizontalController!, y = axes.verticalController!;
    final body = tester.getTopLeft(viewport) + const Offset(120, 100);
    await tester.dragFrom(body, const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(x.offset, greaterThan(40));
    expect(y.offset, 0);
    final horizontal = x.offset;
    await tester.dragFrom(body, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(x.offset, horizontal);
    expect(y.offset, greaterThan(40));

    // 在正文已能向上回滚时向下拖手柄，避免顶端钳制掩盖手势泄漏。
    final before = (x.offset, y.offset);
    final handles = find.byWidgetPredicate((w) => w is Div && w.style?.cursor == SystemMouseCursors.resizeRow);
    final resize = await tester.startGesture(tester.getCenter(handles.hitTestable().first));
    await resize.moveBy(const Offset(0, 20));
    await resize.moveBy(const Offset(0, 12));
    await tester.pump();
    await resize.up();
    await tester.pumpAndSettle();
    expect(controller.rowHeights.values.single, greaterThan(40));
    expect((x.offset, y.offset), before);
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 1)));
}
