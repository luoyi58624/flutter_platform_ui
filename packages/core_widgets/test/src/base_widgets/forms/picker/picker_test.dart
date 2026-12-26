import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

class _FocusPicker extends Picker<int> {
  const _FocusPicker({required super.options});

  @override
  Widget decorateOption(BuildContext context, PickerOptionState<int> option, Div row) =>
      option.focused ? KeyedSubtree(key: ValueKey('lit-${option.column}'), child: row) : row;
}

void main() {
  final options = [
    PickerOption(
      value: 1,
      label: 'A',
      children: [PickerOption(value: 10, label: 'A1')],
    ),
    PickerOption(
      value: 2,
      label: 'B',
      children: [
        PickerOption(value: 20, label: 'B1', disabled: true),
        PickerOption(value: 21, label: 'B2'),
        PickerOption(value: 22, label: 'B3'),
      ],
    ),
    PickerOption(value: 3, label: 'C', disabled: true),
  ];
  Widget host(Widget child) => ElTestApp(
    home: Center(child: SizedBox(width: 320, child: child)),
  );
  Finder row(int column, int value) => find.byKey(ValueKey((column, value)));

  testWidgets('选项只响应列的键盘焦点指示，鼠标点击不误亮并能收起同列焦点环', (tester) async {
    await tester.pumpWidget(host(_FocusPicker(options: options)));
    await tester.tap(row(0, 1), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lit-0')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lit-1')), findsOneWidget);
    final column = FocusManager.instance.primaryFocus;
    await tester.tap(row(1, 10), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, same(column));
    expect(find.byKey(const ValueKey('lit-1')), findsNothing);
  });

  test('解析无效路径与全禁用/空列不回写，不允许相同列值重复或级联环', () {
    final input = <int>[3, 99];
    final picker = Picker(options: options);
    expect(picker.resolve(input).selected, [1, 10]);
    expect(input, [3, 99]);
    expect(Picker<int>(columns: [[], options]).resolve([1, 2]).selected, isEmpty);
    final cycle = <PickerOption<int>>[];
    cycle.add(PickerOption(value: 1, children: cycle));
    expect(() => Picker(options: cycle).resolve([]), throwsArgumentError);
    expect(
      () => Picker(
        columns: [
          [PickerOption(value: 1), PickerOption(value: 1)],
        ],
      ).resolve([]),
      throwsAssertionError,
    );
  });

  testWidgets('空模型点击唯一的回退项也会提交，重复选择同一父项保留已有子路径', (tester) async {
    final model = ValueNotifier(<int>[]);
    addTearDown(model.dispose);
    final changes = <List<int>>[];
    await tester.pumpWidget(host(Picker<int>(modelValue: model, options: [options.first], onChanged: changes.add)));
    await tester.pumpAndSettle();
    expect(model.value, isEmpty);
    await tester.tap(row(0, 1));
    await tester.pumpAndSettle();
    expect(model.value, [1, 10]);
    await tester.tap(row(1, 10));
    await tester.pumpAndSettle();
    expect(changes, [
      [1, 10],
    ]);

    model.value = [2, 22];
    await tester.pumpWidget(host(Picker<int>(modelValue: model, options: options, onChanged: changes.add)));
    await tester.pumpAndSettle();
    final count = changes.length;
    await tester.tap(row(0, 2));
    await tester.pumpAndSettle();
    expect(model.value, [2, 22]);
    expect(changes, hasLength(count));
  });

  testWidgets('级联用户选择只提交一次，禁用/旧行回调门禁，键盘跨列及表单重置', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    final form = GlobalKey<FormState>();
    final data = <String, dynamic>{
      'path': <int>[1, 10],
    };
    final changes = <List<int>>[];
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'path',
            child: Picker(key: key, options: options, onChanged: changes.add),
          ),
        ),
      ),
    );
    final stale = tester.widget<Div>(row(1, 10)).semantics!.properties.onTap!;
    await tester.tap(row(0, 2));
    await tester.pumpAndSettle();
    expect(changes, [
      [2, 21],
    ]);
    expect(data['path'], [2, 21]);
    stale();
    key.currentState!.choose(1, 20);
    await tester.pumpAndSettle();
    expect(changes, hasLength(1));
    key.currentState!.focusColumn(0);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(data['path'], [2, 22]);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.resolved.selected, [1, 10]);
    expect(changes, hasLength(2));
  });

  testWidgets('独立长列虚拟化与外部定位，候选仍可见时不重置滚动，禁用和卸载清理', (tester) async {
    final key = GlobalKey<PickerState<int>>();
    final model = ValueNotifier<List<int>>([700, 1]);
    final changes = <List<int>>[];
    addTearDown(model.dispose);
    final columns = [
      List.generate(1000, (i) => PickerOption(value: i, label: 'item$i')),
      [PickerOption(value: 1), PickerOption(value: 2)],
    ];
    Widget scene({bool disabled = false}) =>
        host(Picker(key: key, columns: columns, modelValue: model, disabled: disabled, onChanged: changes.add));
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    expect(row(0, 700).hitTestable(), findsOneWidget);
    expect(find.byType(Div).evaluate().length, lessThan(100));
    final scroll = tester.widget<Scroll>(find.byType(Scroll).first).controller!;
    final offset = scroll.offset;
    key.currentState!.choose(1, 2);
    await tester.pumpAndSettle();
    expect(model.value, [700, 2]);
    expect(scroll.offset, offset);
    model.value = [10, 1];
    await tester.pumpAndSettle();
    expect(row(0, 10).hitTestable(), findsOneWidget);
    final before = changes.length;
    await tester.pumpWidget(scene(disabled: true));
    key.currentState!.choose(0, 11);
    await tester.pumpAndSettle();
    expect(changes, hasLength(before));
    await tester.pumpWidget(host(SizedBox()));
    model.value = [999, 2];
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
