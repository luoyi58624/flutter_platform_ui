import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../cores/div/support/el_test_app.dart';

void main() {
  Finder row(String label) => find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.child == label);
  Widget host(Widget child, {TextDirection direction = .ltr}) => ElTestApp(
    home: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  );
  final items = [
    ButtonGroupItem(value: 'a', child: 'A'),
    ButtonGroupItem(value: 'b', child: 'B', disabled: true),
    ButtonGroupItem(value: 'c', child: 'C'),
  ];

  testWidgets('单选复用模型，方向键仅移焦并跳过禁用，空格抬起才提交，读屏操作相同', (tester) async {
    final model = ValueNotifier<String?>('a');
    addTearDown(model.dispose);
    final changes = <String?>[];
    await tester.pumpWidget(
      host(ButtonGroup.single(items: items, modelValue: model, onChanged: changes.add, autofocus: true)),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('A')).focusNode!.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tester.widget<Div>(row('C')).focusNode!.hasPrimaryFocus, true);
    expect(model.value, 'a');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(model.value, 'a');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    final a = tester.widget<Div>(row('A')).semantics!;
    expect(a.properties.inMutuallyExclusiveGroup, true);
    a.properties.onTap!();
    await tester.pumpAndSettle();
    expect(changes, ['c', 'a']);
    model.value = 'c';
    await tester.pump();
    expect(tester.widget<Div>(row('C')).selected, true);
    expect(tester.widget<Div>(row('B')).semantics!.properties.onTap, isNull);
  });

  testWidgets('多选不修改初始列表，数量门禁阻止重复动作，表单重置仍走同一模型', (tester) async {
    final form = GlobalKey<FormState>();
    final data = <String, dynamic>{
      'choices': <String>['a'],
    };
    var calls = 0;
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'choices',
            child: ButtonGroup<String>.multi(
              min: 1,
              max: 2,
              items: [
                for (final v in ['a', 'b', 'c']) ButtonGroupItem(value: v, child: v, onPressed: () => calls++),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<Div>(row('a')).disabled, true);
    await tester.tap(row('b'));
    await tester.pumpAndSettle();
    expect(data['choices'], ['a', 'b']);
    expect(calls, 1);
    expect(tester.widget<Div>(row('c')).disabled, true);
    await tester.tapAt(tester.getCenter(row('c')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(data['choices'], ['a']);
    expect(tester.widget<Div>(row('a')).selected, true);
    expect(tester.widget<Div>(row('b')).selected, false);
  });

  testWidgets('RTL/竖向导航、Home/End，按业务值重排保留焦点，命令仅激活一次', (tester) async {
    var calls = 0;
    Widget scene(List<int> order, Axis axis, {bool block = false}) => host(
      ButtonGroup<int>(
        axis: axis,
        block: block,
        autofocus: true,
        items: [for (final i in order) ButtonGroupItem(value: i, child: '$i', onPressed: () => calls++)],
      ),
      direction: .rtl,
    );
    await tester.pumpWidget(scene([1, 2, 3], .horizontal));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    final node = tester.widget<Div>(row('2')).focusNode!;
    expect(node.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([2, 3, 1], .vertical));
    expect(tester.widget<Div>(row('2')).focusNode, same(node));
    expect(node.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(tester.widget<Div>(row('3')).focusNode!.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(tester.widget<Div>(row('2')).focusNode!.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([2, 3, 1], .horizontal, block: true));
    expect(node.hasPrimaryFocus, true);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(scene([], .vertical));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('持焦项禁用或移除后转移到可用项，旧空格序列不会执行命令', (tester) async {
    var calls = 0;
    Widget scene(List<int> values, {bool disableFirst = false}) => host(
      ButtonGroup<int>(
        autofocus: true,
        items: [
          for (final v in values)
            ButtonGroupItem(
              value: v,
              child: '$v',
              disabled: disableFirst && v == values.first,
              onPressed: () => calls++,
            ),
        ],
      ),
    );
    await tester.pumpWidget(scene([1, 2]));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pumpWidget(scene([1, 2], disableFirst: true));
    await tester.pumpAndSettle();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.widget<Div>(row('2')).focusNode!.hasPrimaryFocus, true);
    await tester.pumpWidget(scene([3]));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row('3')).focusNode!.hasPrimaryFocus, true);
    expect(tester.takeException(), isNull);
  });
}
