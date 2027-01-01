import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/el_test_app.dart';

void main() {
  Widget host(Widget child) => App(
    child: ElTestApp(
      home: Center(child: SizedBox(width: 320, child: child)),
    ),
  );
  Finder button(String label) => find.byWidgetPredicate((w) => w is Button && w.child == label);

  testWidgets('日期边界/去时分，月末钳制与草稿取消/确认单次提交，表单重置无额外通知', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final form = GlobalKey<FormState>();
    final initial = DateTime(2024, 1, 31, 14);
    final data = <String, dynamic>{'date': initial};
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'date',
            child: DatePicker(
              key: key,
              confirmText: '确认日期',
              cancelText: '放弃修改',
              min: DateTime(2024, 1, 1, 15),
              max: DateTime(2024, 4, 2, 1),
              onChanged: changes.add,
            ),
          ),
        ),
      ),
    );
    expect(key.currentState!.displayText, '2024-01-31');
    for (final confirm in [false, true]) {
      final result = key.currentState!.open();
      await tester.pumpAndSettle();
      final picker = tester.state<PickerState<int>>(find.byType(Picker<int>));
      picker.choose(1, 2);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.tap(button(confirm ? '确认日期' : '放弃修改'));
      await tester.pumpAndSettle();
      expect(await result, confirm ? DateTime(2024, 2, 29) : null);
    }
    expect(changes, [DateTime(2024, 2, 29)]);
    expect(data['date'], DateTime(2024, 2, 29));
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.value, initial);
    expect(changes, hasLength(1));
    final widget = DatePicker(min: DateTime(2024, 2, 3), max: DateTime(2024, 2, 8));
    expect(widget.resolve(DateTime(2024, 1)), DateTime(2024, 2, 3));
    expect(widget.resolve(DateTime(2025)), DateTime(2024, 2, 8));
  });

  testWidgets('会话互斥，外部值/约束/禁用或卸载撤销旧草稿且不误关覆盖路由', (tester) async {
    final key = GlobalKey<DatePickerState>();
    final model = ValueNotifier<DateTime?>(DateTime(2026, 2, 6));
    addTearDown(model.dispose);
    Widget scene({bool disabled = false, DateTime? max}) =>
        host(DatePicker(key: key, modelValue: model, disabled: disabled, max: max));
    await tester.pumpWidget(scene());
    final first = key.currentState!.open();
    expect(await key.currentState!.open(), isNull);
    await tester.pumpAndSettle();
    model.value = DateTime(2026, 2, 7);
    await tester.pumpAndSettle();
    expect(await first, isNull);
    expect(find.byType(Picker<int>), findsNothing);
    final second = key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(disabled: true));
    await tester.pumpAndSettle();
    expect(await second, isNull);
    expect(await key.currentState!.open(), isNull);
    await tester.pumpWidget(scene());
    final constrained = key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(max: DateTime(2026, 2, 8)));
    await tester.pumpAndSettle();
    expect(await constrained, isNull);
    await tester.pumpWidget(scene());
    final third = key.currentState!.open();
    await tester.pumpAndSettle();
    final overlayKey = GlobalKey();
    final above = Dialog.show<void>(
      key.currentContext!,
      builder: (_) => Div(key: overlayKey, child: 'above'),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(SizedBox()));
    await tester.pumpAndSettle();
    expect(await third, isNull);
    expect(overlayKey.currentContext, isNotNull);
    Navigator.of(overlayKey.currentContext!).pop();
    await tester.pumpAndSettle();
    await above;
    expect(model.value, DateTime(2026, 2, 7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('首帧前卸载也移除刚打开的路由，旧草稿回调不再运行', (tester) async {
    final key = GlobalKey<DatePickerState>();
    await tester.pumpWidget(host(DatePicker(key: key)));
    final result = key.currentState!.open();
    await tester.pumpWidget(host(SizedBox()));
    await tester.pumpAndSettle();
    expect(await result, isNull);
    expect(find.byType(DialogActions), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
