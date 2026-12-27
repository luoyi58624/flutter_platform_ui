import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  Future<void> mount(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Center(child: SizedBox(width: 240, child: child)),
      ),
    );
    await tester.pump();
  }

  Future<void> compose(WidgetTester tester) async {
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '项目jihua',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 2, end: 7),
      ),
    );
    await tester.pump();
  }

  for (final disabled in [true, false]) {
    testWidgets('切换到${disabled ? '禁用' : '只读'}时撤销候选而非触发用户提交，重新编辑不丢之前的历史', (tester) async {
      final changes = <String>[];
      final model = ValueNotifier('');
      addTearDown(model.dispose);
      Input input(bool locked) =>
          Input(modelValue: model, disabled: disabled && locked, readOnly: !disabled && locked, onChanged: changes.add);
      await mount(tester, input(false));
      final state = tester.state<InputState>(find.byType(Input));
      await tester.tap(find.byType(Input));
      await tester.pump();
      tester.testTextInput.enterText('项目');
      await compose(tester);
      expect(state.isComposing, isTrue);
      tester.testTextInput.log.clear();
      await mount(tester, input(true));
      await tester.pumpAndSettle();
      expect(state.isComposing, isFalse);
      expect(state.text, '项目');
      expect(changes, ['项目']);
      expect(model.value, '项目');
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(tester.testTextInput.log.map((e) => e.method), isNot(contains('TextInput.setClient')));
      await mount(tester, input(false));
      expect(state.undo(), isTrue);
      expect(model.value, '');
      expect(state.redo(), isTrue);
      expect(model.value, '项目');
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  testWidgets('清空或外部同步放弃候选，不执行格式化；撤销恢复被覆盖的词，不恢复拼音', (tester) async {
    final model = ValueNotifier('项目计划');
    addTearDown(model.dispose);
    final calls = <String>[];
    await mount(
      tester,
      Input(
        modelValue: model,
        onChanged: calls.add,
        inputFormatters: [
          TextInputFormatter.withFunction((old, next) {
            calls.add('format');
            return next;
          }),
        ],
      ),
    );
    final state = tester.state<InputState>(find.byType(Input));
    await tester.tap(find.byType(Input));
    await tester.pump();
    const selection = TextSelection(baseOffset: 4, extentOffset: 2);
    for (final clear in [true, false]) {
      state.setSelection(selection);
      await compose(tester);
      if (clear) {
        state.clear();
      } else {
        model.value = '已归档';
      }
      final next = clear ? '' : '已归档';
      expect(calls, [next]);
      expect(state.text, next);
      expect(state.undo(), isTrue);
      expect(model.value, '项目计划');
      expect(state.selection, selection);
      expect(state.canUndo, isFalse);
      calls.clear();
      await tester.pump();
    }
  });

  testWidgets('同一个编辑器改绑等值通知器，不把原记录的候选或撤销历史带进新记录', (tester) async {
    final first = ValueNotifier('旧');
    final second = ValueNotifier('项目');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final calls = <String>[];
    Input field(ValueNotifier<String> model) => Input(modelValue: model, onChanged: calls.add);
    await mount(tester, field(first));
    final state = tester.state<InputState>(find.byType(Input));
    await tester.tap(find.byType(Input));
    await tester.pump();
    tester.testTextInput.enterText('项目');
    await compose(tester);
    await mount(tester, field(first));
    expect(state.isComposing, isTrue);
    await mount(tester, field(second));
    expect(tester.state<InputState>(find.byType(Input)), same(state));
    expect(state.text, '项目');
    expect(state.isComposing, isFalse);
    expect(state.undo(), isFalse);
    expect(state.redo(), isFalse);
    expect(state.selection, const TextSelection.collapsed(offset: 2));
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('新');
    await tester.pump();
    expect(second.value, '新');
    expect(first.value, '项目');
    expect(calls, ['项目', '新']);
  });

  testWidgets('重置或切换表单字段会隔离历史，同一字段常规赋值仍可撤销', (tester) async {
    final data = <String, dynamic>{'a': '初始', 'b': '另一行'};
    final form = GlobalKey<FormState>();
    Widget page(String prop) => Form(
      key: form,
      model: data,
      child: FormItem(prop: prop, child: const Input()),
    );
    await mount(tester, page('a'));
    final state = tester.state<InputState>(find.byType(Input));
    state.selectAll();
    state.insertText('甲');
    form.currentState!.setField('a', '乙');
    await tester.pump();
    expect(state.undo(), isTrue);
    expect(data['a'], '甲');
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(state.text, '初始');
    expect(state.canUndo || state.canRedo, isFalse);
    state.selectAll();
    state.insertText('私有');
    await mount(tester, page('b'));
    expect(tester.state<InputState>(find.byType(Input)), same(state));
    expect(state.text, '另一行');
    expect(state.undo(), isFalse);
    expect(data, {'a': '私有', 'b': '另一行'});
  });

  testWidgets('原本为空的输入清空候选没有可撤销项，普通失焦仍正常确认', (tester) async {
    final changes = <String>[];
    await mount(tester, Input(onChanged: changes.add));
    final state = tester.state<InputState>(find.byType(Input));
    await tester.tap(find.byType(Input));
    await tester.pump();
    await compose(tester);
    state.clear();
    expect(state.undo(), isFalse);
    expect(changes, isEmpty);
    await compose(tester);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(changes, ['项目jihua']);
    expect(state.isComposing, isFalse);
    expect(state.undo(), isTrue);
    expect(state.text, '');
  });
}
