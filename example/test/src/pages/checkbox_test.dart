import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('复选框示例：半选、全选、清空和单项选择联动', (tester) async {
    Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
    final boxes = find.byWidgetPredicate((widget) => widget is Checkbox);
    bool? checked(int index) {
      final props = tester.renderObject<RenderDiv>(boxes.at(index)).semantics!.properties;
      return props.mixed == true ? null : props.checked;
    }

    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await Scroll.reveal(tester.element(label('复选框')));
    await tester.tap(label('复选框'));
    await tester.pumpAndSettle();
    expect(List.generate(5, checked), [false, null, true, false, false]);
    await tester.tap(label('自动保存'));
    await tester.tap(label('全选'));
    await tester.pump();
    expect(List.generate(5, checked), [true, true, true, true, true]);
    await tester.tap(label('全选'));
    await tester.pump();
    expect(List.generate(5, checked), [true, false, false, false, false]);
    await tester.tap(label('照片'));
    await tester.pump();
    expect(List.generate(5, checked), [true, null, false, true, false]);
  });
}
