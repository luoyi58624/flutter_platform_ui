import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

/// 从公开入口覆写编辑器根节点，验证样式和构建钩子能一起使用。
class _CustomEditable extends Editable {
  const _CustomEditable({required super.style});

  @override
  _CustomEditableState createState() => _CustomEditableState();
}

class _CustomEditableState extends EditableState<_CustomEditable> {
  late Div root;

  @override
  Div buildDiv(BuildContext context, Widget content) => root = super.buildDiv(context, content);
}

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(child: SizedBox(width: 280, child: child)),
        ),
      ),
    );
    await tester.pump();
  }

  final input = find.byType(Input);
  final number = find.byType(InputNumber);

  testWidgets('触摸在两个独立输入框间一次切换，外部滑动保留焦点、轻点空白才收键盘', (tester) async {
    final first = FocusNode(), second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final changes = <String>[];
    const gap = SizedBox(height: 64, width: 280);
    const control = SizedBox(width: 48, height: 44);
    final group = Object();
    await show(
      tester,
      Div(
        style: const Style(bgColor: Color(0xffffffff)),
        child: Column(
          mainAxisSize: .min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Input(focusNode: first, tapRegionGroupId: group, style: const Style(height: 44)),
                ),
                TapRegion(groupId: group, behavior: .opaque, child: control),
              ],
            ),
            gap,
            Input(focusNode: second, style: const Style(height: 44), onChanged: changes.add),
          ],
        ),
      ),
    );
    await tester.tap(input.first);
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    await tester.tap(input.last);
    await tester.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
    expect(first.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('下一项');
    await tester.pump();
    expect(changes, ['下一项']);
    await tester.tap(input.first);
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    await tester.tapAt(tester.getCenter(find.byWidget(control)));
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    final blank = tester.getCenter(find.byWidget(gap));
    final canceled = await tester.startGesture(blank);
    await canceled.cancel();
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    await tester.dragFrom(blank, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(first.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('自定义编辑器通过 buildDiv 构建根节点，重建时更新 style', (tester) async {
    for (final color in [Color(0xff336699), Color(0xff996633)]) {
      await show(tester, _CustomEditable(style: Style(color: color)));
      final state = tester.state<_CustomEditableState>(find.byType(_CustomEditable));
      expect(find.byWidget(state.root), findsOneWidget);
      expect(state.root.style?.color, color);
    }
  });

  testWidgets('编辑器内嵌按钮保持主焦点，阻止正文定位后选区不变，键盘仍可遍历', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<EditableState>();
    var taps = 0;
    await show(
      tester,
      Editable(
        key: key,
        focusNode: focus,
        initialText: 'secret',
        maxLine: 1,
        style: Style(height: 44),
        contentBuilder: (_, editable) => Row(
          children: [
            Expanded(child: editable),
            Button(
              style: Style(width: 44, height: 44),
              event: Event(onTapDown: (event) => event.stopPropagation()),
              onTap: (event) {
                event.stopPropagation();
                taps++;
              },
              child: '眼睛',
            ),
          ],
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    key.currentState!.setSelection(TextSelection(baseOffset: 1, extentOffset: 4));
    await tester.pump();
    final selected = key.currentState!.selection;
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.tap(find.byType(Button));
    await tester.pump();
    expect(taps, 1);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(key.currentState!.selection, selected);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isFalse);
  });

  testWidgets('两种输入框默认有边框，传入样式后只保留 Editable 的命中与方向规则', (tester) async {
    final root = find.byWidgetPredicate((widget) => widget is Div && widget.focusNode != null);
    for (final field in const [Input(), InputNumber()]) {
      await show(tester, field);
      final style = tester.widget<Div>(root).style!;
      expect(style.border, isNotNull);
      expect(style.onFocus?.border, isNotNull);
      expect(style.onDisabled, isNotNull);
    }
    for (final style in const [Style(), Style(color: .new(0xff336699))]) {
      await show(tester, Editable(maxLine: 1, style: style));
      final expected = tester.widget<Div>(root).style;
      for (final field in [Input(style: style), InputNumber(style: style)]) {
        await show(
          tester,
          Div(
            style: const .new(
              vars: {
                Tokens.input: InputThemeData(style: .new(padding: .all(24))),
                Tokens.inputNumber: Style(fontSize: 18),
              },
            ),
            child: field,
          ),
        );
        expect(tester.widget<Div>(root).style, expected);
        expect(find.byType(Button), findsNothing);
      }
    }
  });

  testWidgets('文本组字只在确认时写回，外部修改能覆盖候选，清空后可撤销', (tester) async {
    final model = ValueNotifier('');
    addTearDown(model.dispose);
    final changes = <String>[];
    await show(tester, Input(modelValue: model, onChanged: changes.add, onClear: () => changes.add('clear')));
    final state = tester.state<InputState>(input);
    state.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    expect(state.text, '你');
    expect(changes, isEmpty);
    state.debugBuffer.finishImeComposition();
    expect(model.value, '你');
    state.debugBuffer.applyInput(1, 1, 'hao', composing: TextRange(start: 1, end: 4));
    model.value = '你好';
    expect(state.isComposing, isFalse);
    expect(state.text, '你好');
    state.clear();
    expect(model.value, '');
    expect(changes, ['你', '你好', '', 'clear']);
    expect(state.undo(), isTrue);
    expect(model.value, '你好');
    await tester.pump();
  });

  testWidgets('单行用户输入去换行、限长和格式化，外部值不受限制也不回调', (tester) async {
    final changes = <String>[];
    Input field(String value) => Input(
      value: value,
      onChanged: changes.add,
      maxLength: 4,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    );
    await show(tester, field(''));
    final state = tester.state<InputState>(input);
    state.insertText('1\n2a34');
    expect(changes, ['123']);
    await show(tester, field('外部值12345'));
    expect(state.text, '外部值12345');
    expect(changes, ['123']);
  });

  testWidgets('受控文本拒绝时恢复原文，回传时保留光标，不重复回调', (tester) async {
    final requests = <String>[];
    Widget field(String text) => Input(value: text, onChanged: requests.add);
    await show(tester, field('ab'));
    final state = tester.state<InputState>(input);
    state.setSelection(const .collapsed(offset: 1));
    state.insertText('x');
    expect(requests, ['axb']);
    expect(state.value, 'ab');
    await tester.pump();
    expect(state.text, 'ab');
    expect(state.selection.extentOffset, 1);
    state.insertText('y');
    await show(tester, field('ayb'));
    expect(state.value, 'ayb');
    expect(state.text, 'ayb');
    expect(state.selection.extentOffset, 2);
    expect(requests, ['axb', 'ayb']);
    state.clear();
    await tester.pump();
    expect(state.text, 'ayb');
    expect(requests.last, '');
  });

  testWidgets('受控文本同帧改回原文仍报告最后一次操作，不监听则保留原文', (tester) async {
    final requests = <String>[];
    await show(tester, Input(value: 'a', onChanged: requests.add));
    final state = tester.state<InputState>(input);
    state.insertText('b');
    state.selectAll();
    state.insertText('a');
    await tester.pump();
    expect(requests, ['ab', 'a']);
    expect(state.text, 'a');
    await show(tester, const Input(value: '固定'));
    state.insertText('b');
    await tester.pump();
    expect(state.text, '固定');
  });

  testWidgets('受控数字在回传之前失焦，不重复上报，也不丢失被接受的数值', (tester) async {
    final requests = <num?>[];
    Widget field(num value) => InputNumber(value: value, onChanged: requests.add);
    await show(tester, field(5));
    await tester.tap(number);
    await tester.pump();
    final state = tester.state<InputNumberState>(number);
    state.selectAll();
    state.insertText('7');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.idle();
    expect(state.focused, isFalse);
    await show(tester, field(7));
    expect(requests, [7]);
    expect(state.text, '7');
    expect(state.value, 7);
  });

  testWidgets('受控数字保留中间态，接受后保留草稿，拒绝后恢复原值', (tester) async {
    final requests = <num?>[];
    Widget field(num value) => InputNumber(value: value, onChanged: requests.add);
    await show(tester, field(5));
    final state = tester.state<InputNumberState>(number);
    state.selectAll();
    state.insertText('-');
    await tester.pump();
    expect(state.text, '-');
    expect(requests, isEmpty);
    state.insertText('1.');
    await show(tester, field(-1));
    expect(state.text, '-1.');
    expect(requests, [-1]);
    state.insertText('2');
    await tester.pump();
    expect(state.text, '-1');
    expect(state.value, -1);
    expect(requests, [-1, -1.2]);
  });

  testWidgets('回调内校正模型时保留最新值，替换模型后解除旧订阅', (tester) async {
    final first = ValueNotifier('a');
    final second = ValueNotifier('new');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await show(tester, Input(modelValue: first, onChanged: (text) => first.value = text.toUpperCase()));
    final state = tester.state<InputState>(input);
    state.insertText('b');
    expect(first.value, 'AB');
    expect(state.text, 'AB');
    await show(tester, Input(modelValue: second));
    first.value = 'old';
    expect(state.text, 'new');
    state.insertText('!');
    expect(second.value, 'new!');
  });

  testWidgets('单行回车先通知动作和全文再失焦，密码遮蔽不改变模型内容', (tester) async {
    final changes = <String>[];
    await show(
      tester,
      Input(obscureText: true, onAction: (action) => changes.add(action.name), onSubmitted: changes.add),
    );
    await tester.tap(input);
    await tester.pump();
    final state = tester.state<InputState>(input);
    expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
    tester.testTextInput.enterText('secret');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(changes, ['done', 'secret']);
    expect(state.focused, isFalse);
  });

  testWidgets('多行按行数增高，达到上限后纵向滚动，回车不提交', (tester) async {
    final submitted = <String>[];
    await show(tester, Input.textarea(minLine: 1, maxLine: 3, onSubmitted: submitted.add));
    final first = tester.getSize(input).height;
    await tester.tap(input);
    await tester.pump();
    final state = tester.state<InputState>(input);
    state.insertText('第一行\n第二行');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final third = tester.getSize(input).height;
    expect(third, greaterThan(first));
    expect(state.text, '第一行\n第二行\n');
    expect(submitted, isEmpty);
    state.insertText('三\n四\n五');
    await tester.pumpAndSettle();
    expect(tester.getSize(input).height, third);
    expect(state.scrollState!.maxScrollExtent, greaterThan(0));
  });

  testWidgets('表单按字段接管不同值类型，写入和重置同步到编辑区', (tester) async {
    final data = <String, dynamic>{'name': 123, 'amount': '12.5'};
    final key = GlobalKey<FormState>();
    final changes = <num?>[];
    await show(
      tester,
      Form(
        key: key,
        model: data,
        child: Column(
          mainAxisSize: .min,
          children: [
            FormItem(prop: 'name', child: Input()),
            FormItem(
              prop: 'amount',
              child: InputNumber(precision: 2, onChanged: changes.add),
            ),
          ],
        ),
      ),
    );
    final name = tester.state<InputState>(input);
    final amount = tester.state<InputNumberState>(number);
    expect(name.text, '123');
    expect(amount.text, '12.50');
    name.insertText('4');
    amount.clear();
    expect(data, {'name': '1234', 'amount': null});
    key.currentState!.setField('amount', 8);
    await tester.pump();
    expect(amount.text, '8.00');
    key.currentState!.reset();
    await tester.pump();
    expect(name.text, '123');
    expect(amount.text, '12.50');
    expect(changes, [null]);
  });

  testWidgets('重置与更换等值模型时取消组字和数字草稿，普通重建不打断编辑', (tester) async {
    final key = GlobalKey<FormState>();
    final changes = <Object?>[];
    final data = <String, dynamic>{'name': '', 'amount': 1};
    Widget scene(Map<String, dynamic> model) => Form(
      key: key,
      model: model,
      child: Column(
        mainAxisSize: .min,
        children: [
          FormItem(
            prop: 'name',
            child: Input(onChanged: changes.add),
          ),
          FormItem(
            prop: 'amount',
            child: InputNumber(precision: 2, onChanged: changes.add),
          ),
        ],
      ),
    );
    await show(tester, scene(data));
    final name = tester.state<InputState>(input);
    final amount = tester.state<InputNumberState>(number);
    for (final replace in [false, true]) {
      name.debugBuffer.applyInput(0, 0, 'ni', composing: TextRange(start: 0, end: 2));
      amount.selectAll();
      amount.insertText('1.');
      await show(tester, scene(data));
      expect(name.text, 'ni');
      expect(amount.text, '1.');
      if (replace) {
        await show(tester, scene({...data}));
      } else {
        key.currentState!.reset();
        await tester.pump();
      }
      expect(name.text, isEmpty);
      expect(name.isComposing, isFalse);
      expect(amount.text, '1.00');
      expect(changes, isEmpty);
      expect(data, {'name': '', 'amount': 1});
    }
  });

  testWidgets('数字保留负号和小数点草稿，拒绝非法编辑，失焦时才限制范围', (tester) async {
    final model = ValueNotifier<num?>(2);
    addTearDown(model.dispose);
    await show(tester, InputNumber(modelValue: model, min: -5, max: 5, precision: 2, unit: 'kg'));
    final state = tester.state<InputNumberState>(number);
    await tester.tap(number);
    await tester.pump();
    expect(tester.testTextInput.setClientArgs!['inputType']['name'], 'TextInputType.number');
    state.selectAll();
    state.insertText('-');
    expect(state.text, '-');
    expect(model.value, 2);
    state.insertText('8.');
    state.insertText('1.');
    state.insertText('a');
    expect(state.text, '-8.');
    expect(model.value, -8);
    await tester.tapAt(Offset(10, 10));
    await tester.pumpAndSettle();
    expect(state.text, '-5.00');
    expect(model.value, -5);
    state.clear();
    expect(model.value, isNull);
    expect(state.text, isEmpty);
  });

  testWidgets('精度按十进制中点舍入，显示值与失焦回写一致，20 位精度不暴露二进制尾数', (tester) async {
    final amount = ValueNotifier<num?>(1.005);
    addTearDown(amount.dispose);
    await show(tester, InputNumber(modelValue: amount, precision: 2));
    final state = tester.state<InputNumberState>(number);
    expect(state.text, '1.01');
    for (final (draft, committed) in [
      ('1.005', '1.01'),
      ('-2.675', '-2.68'),
      ('9.995', '10.00'),
      ('-0.0049', '0.00'),
      ('0.005', '0.01'),
    ]) {
      await tester.tap(number);
      await tester.pump();
      tester.testTextInput.enterText(draft);
      await tester.pump();
      expect(state.text, draft);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(state.text, committed);
      expect(amount.value, num.parse(committed));
    }
    amount.value = .1;
    await show(tester, InputNumber(modelValue: amount, precision: 20, step: .1));
    expect(state.text, '0.10000000000000000000');
    state.stepBy(1);
    expect(state.text, '0.20000000000000000000');
  });

  testWidgets('科学计数的外部小数转为允许继续编辑的纯数字草稿', (tester) async {
    final model = ValueNotifier<num?>(1e-7);
    addTearDown(model.dispose);
    await show(tester, InputNumber(modelValue: model, step: 1e-7));
    final state = tester.state<InputNumberState>(number);
    expect(state.text, '0.0000001');
    state.stepBy(1);
    expect(state.text, '0.0000002');
    state.setSelection(TextSelection.collapsed(offset: state.text.length));
    state.insertText('5');
    expect(state.value, 2.5e-7);
  });

  testWidgets('严格步进在正负十进制中点都向远离零的方向取整', (tester) async {
    await show(tester, InputNumber(step: .1, stepStrictly: true, precision: 2));
    final state = tester.state<InputNumberState>(number);
    for (final sign in [1, -1]) {
      await tester.tap(number);
      await tester.pump();
      state.selectAll();
      state.insertText((sign * .15).toString());
      expect(state.value, sign * .15);
      await tester.tapAt(Offset(10, 10));
      await tester.pumpAndSettle();
      expect(state.value, sign * .2);
      expect(state.text, (sign * .2).toStringAsFixed(2));
    }
  });

  testWidgets('外部调用和键盘各步进一次，保留输入焦点，到达边界停止', (tester) async {
    final changes = <num?>[];
    final model = ValueNotifier<num?>(.1);
    addTearDown(model.dispose);
    await show(tester, InputNumber(modelValue: model, step: .1, min: 0, max: .3, onChanged: changes.add));
    final state = tester.state<InputNumberState>(number);
    await tester.tap(number);
    await tester.pump();
    state.stepBy(1);
    await tester.pumpAndSettle();
    expect(state.focused, isTrue);
    expect(state.text, '0.2');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(state.canIncrease, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(changes, [.2, .3, .2]);
  });

  testWidgets('只读和禁用不能通过步进修改，窄类型的数值绑定会被拒绝', (tester) async {
    final narrow = ValueNotifier<int?>(1);
    addTearDown(narrow.dispose);
    expect(() => InputNumber(modelValue: narrow), throwsAssertionError);
    for (final disabled in [true, false]) {
      await show(tester, InputNumber(value: 2, readOnly: !disabled, disabled: disabled));
      final state = tester.state<InputNumberState>(number);
      expect(state.canIncrease || state.canDecrease, isFalse);
      state.stepBy(2);
      expect(state.value, 2);
    }
  });

  testWidgets('方向键先交给调用方与输入法，再处理数字步进', (tester) async {
    final model = ValueNotifier<num?>(5);
    addTearDown(model.dispose);
    await show(
      tester,
      InputNumber(
        modelValue: model,
        onKeyEvent: (_, event) => event.logicalKey == LogicalKeyboardKey.arrowDown ? .handled : .ignored,
      ),
    );
    await tester.tap(number);
    await tester.pump();
    final state = tester.state<InputNumberState>(number);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(state.value, 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(state.value, 6);
    state.debugBuffer.applyInput(0, 1, '7', composing: TextRange(start: 0, end: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(state.value, 6);
    state.stepBy(-1, selectText: true);
    expect(state.isComposing, isTrue);
    expect(state.canIncrease || state.canDecrease, isFalse);
    expect(state.text, '7');
    expect(state.value, 6);
    state.debugBuffer.finishImeComposition();
    expect(state.value, 7);
    await tester.pumpWidget(const SizedBox.shrink());
    state.stepBy(1);
    expect(state.canIncrease || state.canDecrease, isFalse);
  });
}
