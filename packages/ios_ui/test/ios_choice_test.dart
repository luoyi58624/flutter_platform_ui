import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
  Widget app(Widget child, {IosVersion version = .ios26}) {
    Components.instance = IosComponents(version: version);
    return App(
      child: IosApp(
        home: Center(child: SizedBox(width: 256, child: child)),
      ),
    );
  }

  const options = <Option>[
    .new(value: 'a', label: 'A'),
    .new(value: 'b', label: 'B', disabled: true),
    .new(value: 'c', label: 'C'),
    .new(value: 'd', label: 'D'),
  ];

  testWidgets('半选优先恢复选中，空格可操作；禁用阻止修改', (tester) async {
    final focus = FocusNode();
    final model = ValueNotifier(false);
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    Widget field({bool mixed = false, bool disabled = false}) =>
        Checkbox.toggle(focusNode: focus, label: 'Alerts', modelValue: model, indeterminate: mixed, disabled: disabled);
    await tester.pumpWidget(app(field(mixed: true)));
    await tester.tap(label('Alerts'));
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    await tester.pumpWidget(app(field(), version: .ios18));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(model.value, isFalse);
    await tester.pumpWidget(app(field(disabled: true)));
    await tester.tapAt(tester.getCenter(label('Alerts')));
    await tester.pumpAndSettle();
    expect(model.value, isFalse);
  });

  testWidgets('多选上限、下限和单项禁用同时生效，提交新列表', (tester) async {
    final initial = ['a'];
    final values = ValueNotifier(initial);
    addTearDown(values.dispose);
    await tester.pumpWidget(
      app(
        CheckboxGroup<String>(
          modelValue: values,
          min: 1,
          max: 2,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              for (final item in options) Checkbox(value: item.value, label: item.label, disabled: item.disabled),
            ],
          ),
        ),
      ),
    );
    for (final item in ['A', 'B', 'C', 'D']) {
      await tester.tapAt(tester.getCenter(label(item)));
      await tester.pumpAndSettle();
    }
    expect(values.value, ['a', 'c']);
    expect(initial, ['a']);
    await tester.tap(label('A'));
    await tester.pumpAndSettle();
    expect(values.value, ['c']);
  });

  testWidgets('单选组支持取消选择和程序同步，不会激活禁用项', (tester) async {
    final selected = ValueNotifier<String?>('a');
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      app(
        RadioGroup<String>(
          modelValue: selected,
          required: false,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              for (final item in options) Radio(value: item.value, label: item.label, disabled: item.disabled),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(label('B')));
    await tester.pump();
    expect(selected.value, 'a');
    await tester.tap(label('D'));
    await tester.pumpAndSettle();
    expect(selected.value, 'd');
    await tester.tap(label('D'));
    await tester.pumpAndSettle();
    expect(selected.value, isNull);
    selected.value = 'c';
    await tester.pumpAndSettle();
    await tester.tap(label('C'));
    await tester.pumpAndSettle();
    expect(selected.value, isNull);
  });

  testWidgets('步进器大整数也只走一档，旧读屏动作不写入新模型', (tester) async {
    final a = ValueNotifier(123456789123456.0);
    final b = ValueNotifier(.125);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    Widget field(ValueNotifier<double> model, double step) => app(IosStepper(modelValue: model, step: step, max: 1e16));
    VoidCallback increase() => tester
        .widgetList<Div>(find.byType(Div))
        .singleWhere((w) => w.semantics?.properties.label == '增加')
        .semantics!
        .properties
        .onTap!;

    await tester.pumpWidget(field(a, 1));
    final old = increase();
    old();
    expect(a.value, 123456789123457);
    await tester.pumpWidget(field(b, .1));
    old();
    expect(b.value, .125);
    final add = increase();
    add();
    add();
    expect(b.value, .325);
  });

  testWidgets('步进器按住连发，松开不多提交，十进制到达上限后停止', (tester) async {
    final value = ValueNotifier(0.0);
    addTearDown(value.dispose);
    final changes = <double>[];
    await tester.pumpWidget(
      app(
        Center(
          child: IosStepper(modelValue: value, step: .1, max: 1, onChanged: changes.add),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(IosStepper));
    final plus = center.translate(23, 0);
    await tester.tapAt(plus);
    await tester.pumpAndSettle();
    expect(value.value, .1);
    final finger = await tester.startGesture(plus);
    await tester.pump(const .new(milliseconds: 720));
    expect(value.value, .4);
    await finger.up();
    await tester.pumpAndSettle();
    expect(value.value, .4);
    final held = await tester.startGesture(plus);
    await tester.pump(const .new(seconds: 2));
    await held.up();
    await tester.pumpAndSettle();
    expect(value.value, 1);
    expect(changes.length, 10);
    await tester.tapAt(plus);
    expect(changes.length, 10);
  });

  testWidgets('步进器连发期间外部改值或替换模型，旧手势不能再写入', (tester) async {
    final a = ValueNotifier(1.0);
    final b = ValueNotifier(5.0);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    Widget stepper(ValueNotifier<double> model) => app(Center(child: IosStepper(modelValue: model)));
    await tester.pumpWidget(stepper(a));
    final plus = tester.getCenter(find.byType(IosStepper)).translate(23, 0);
    final hold = await tester.startGesture(plus);
    await tester.pump(const .new(milliseconds: 460));
    expect(a.value, 2);
    a.value = 12;
    await tester.pump(const .new(milliseconds: 250));
    await hold.up();
    expect(a.value, 12);

    final first = await tester.startGesture(plus);
    await tester.pumpWidget(stepper(b));
    await tester.pump(const .new(milliseconds: 500));
    await first.up();
    expect(b.value, 5);
    await tester.tapAt(plus);
    await tester.pumpAndSettle();
    expect(b.value, 6);
  });

  testWidgets('步进器按下后滑到另一侧才松手，边界环绕；移出取消且卸载不留定时器', (tester) async {
    final value = ValueNotifier(0.0);
    addTearDown(value.dispose);
    await tester.pumpWidget(
      app(
        Center(child: IosStepper(modelValue: value, max: 5, wraps: true)),
        version: .ios18,
      ),
    );
    final center = tester.getCenter(find.byType(IosStepper));
    final plus = center.translate(23, 0);
    final gesture = await tester.startGesture(plus);
    await gesture.moveTo(center.translate(-23, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(value.value, 5);
    final cancel = await tester.startGesture(plus);
    await cancel.moveBy(const .new(0, 100));
    await tester.pump(const .new(milliseconds: 800));
    await cancel.up();
    expect(value.value, 5);
    await tester.tapAt(plus);
    await tester.pumpAndSettle();
    expect(value.value, 0);
    final pending = await tester.startGesture(plus);
    await tester.pumpWidget(const SizedBox());
    await pending.cancel();
    await tester.pump(const .new(seconds: 1));
    expect(value.value, 0);
  });
}
