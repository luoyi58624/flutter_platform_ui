import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../cores/div/support/el_test_app.dart';

void main() {
  const options = [
    SelectOption(value: 'a', label: 'Alpha'),
    SelectOption(value: 'b', label: 'Beta', disabled: true),
    SelectOption(value: 'c', label: 'Gamma'),
  ];
  Finder option(String value) => find.byKey(ValueKey(value));
  Widget host(Widget child) => ElTestApp(
    home: Center(child: SizedBox(width: 240, child: child)),
  );

  testWidgets('单选提交一次，触发器再次点击只关闭；清除不重开，外部模型仍按基础契约通知', (tester) async {
    final model = ValueNotifier<String?>('a');
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(Select(key: key, options: options, modelValue: model, onChanged: changes.add, clearable: true)),
    );
    await tester.tap(find.byType(Select<String>));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, true);
    await tester.tap(find.byType(Select<String>));
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, false);
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.tap(option('c'));
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    expect(model.value, 'c');
    expect(key.currentState!.triggerFocusNode.hasPrimaryFocus, true);
    await tester.tap(find.byKey(ValueKey('select-clear')));
    await tester.pumpAndSettle();
    expect(changes, ['c', null]);
    expect(key.currentState!.isOpen, false);
    model.value = 'a';
    await tester.pumpAndSettle();
    expect(changes, ['c', null, 'a']);
    expect(key.currentState!.displayText, 'Alpha');
  });

  testWidgets('搜索不提交业务值，组字按键不选项，键盘候选与点击保留输入法焦点', (tester) async {
    final key = GlobalKey<SelectState<String>>();
    final changes = <String?>[];
    await tester.pumpWidget(
      host(Select(key: key, options: options, value: 'a', searchable: true, onChanged: changes.add)),
    );
    await tester.tap(find.byType(Input));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    final input = state.searchInputKey.currentState!;
    input.selectAll();
    input.insertText('Ga');
    await tester.pumpAndSettle();
    expect(state.visibleOptions.map((o) => o.value), ['c']);
    expect(state.value, 'a');
    expect(changes, isEmpty);
    input.debugBuffer.applyInput(0, input.text.length, '你', composing: TextRange(start: 0, end: 1));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(state.value, 'a');
    expect(input.isComposing, true);
    input.debugBuffer.finishImeComposition();
    await tester.pumpAndSettle();
    expect(state.visibleOptions, isEmpty);
    input.selectAll();
    input.insertText('Ga');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, ['c']);
    expect(state.isOpen, false);
    expect(input.text, 'Gamma');
    expect(state.triggerFocusNode.hasPrimaryFocus, true);
    expect(tester.testTextInput.hasAnyClients, true);
    state.open();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(state.isOpen, false);
  });

  testWidgets('多选数量限制与表单复用，禁用不提交，重置和清除不修改初值列表', (tester) async {
    final form = GlobalKey<FormState>();
    final key = GlobalKey<SelectState<String>>();
    final initial = <String>['a'];
    final data = <String, dynamic>{'choices': initial};
    var changes = 0;
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          child: FormItem(
            prop: 'choices',
            child: Select<String>.multi(
              key: key,
              min: 1,
              max: 2,
              clearable: true,
              options: [
                for (final value in ['a', 'b', 'c']) SelectOption(value: value),
              ],
              onValuesChanged: (_) => changes++,
            ),
          ),
        ),
      ),
    );
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(option('a')).disabled, true);
    await tester.tap(option('b'));
    await tester.pumpAndSettle();
    expect(data['choices'], ['a', 'b']);
    expect(changes, 1);
    expect(key.currentState!.isOpen, true);
    expect(tester.widget<Div>(option('c')).disabled, true);
    key.currentState!.choose('c');
    expect(changes, 1);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(data['choices'], ['a']);
    expect(initial, ['a']);
    key.currentState!.clear();
    await tester.pumpAndSettle();
    expect(data['choices'], isEmpty);
    expect(changes, 2);
    expect(tester.takeException(), isNull);
  });
}
