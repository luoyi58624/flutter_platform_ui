import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as flutter show SingleChildScrollView;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final key = GlobalKey<FormState>();
  Future<FormState> show(
    WidgetTester tester,
    Map<String, dynamic> model,
    List<Widget> children, {
    Map<String, List<FormRule>>? rules,
  }) async {
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: Form(
                key: key,
                model: model,
                rules: rules,
                child: Column(mainAxisSize: .min, children: children),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return key.currentState!;
  }

  testWidgets('分组首错跳过禁用、隐藏和排除遍历的选项，已有合法选项焦点不被重置', (tester) async {
    final disabled = FocusNode();
    final hidden = FocusNode();
    final skip = FocusNode(skipTraversal: true);
    final first = FocusNode();
    final second = FocusNode();
    for (final node in [disabled, hidden, skip, first, second]) {
      addTearDown(node.dispose);
    }
    final form = await show(
      tester,
      <String, dynamic>{'answer': null},
      [
        FormItem(
          prop: 'answer',
          child: RadioGroup<String>(
            child: Column(
              mainAxisSize: .min,
              children: [
                Radio(value: 'disabled', disabled: true, focusNode: disabled),
                Offstage(
                  child: Radio(value: 'hidden', focusNode: hidden),
                ),
                Radio(value: 'skip', focusNode: skip),
                Radio(value: 'first', focusNode: first),
                Radio(value: 'second', focusNode: second),
              ],
            ),
          ),
        ),
      ],
      rules: const {
        'answer': [RequiredFormRule(message: '请选择')],
      },
    );
    expect(form.validate(), isFalse);
    await tester.pump();
    expect(first.hasFocus, isFalse);
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    second.requestFocus();
    await tester.pump();
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
  });

  testWidgets('复合字段先聚焦根操作，不误落到辅助按键或同一表单项的外部控件', (tester) async {
    final sibling = FocusNode();
    final root = FocusNode();
    final accessory = FocusNode();
    addTearDown(sibling.dispose);
    addTearDown(root.dispose);
    addTearDown(accessory.dispose);
    final form = await show(
      tester,
      <String, dynamic>{'choice': null},
      [
        FormItem(
          prop: 'choice',
          child: Row(
            children: [
              Focus(focusNode: sibling, child: const SizedBox.square(dimension: 25)),
              RadioGroup<String>(
                child: Focus(
                  focusNode: root,
                  child: Focus(focusNode: accessory, child: const SizedBox.square(dimension: 35)),
                ),
              ),
            ],
          ),
        ),
      ],
      rules: const {
        'choice': [RequiredFormRule(message: '请确认')],
      },
    );
    sibling.requestFocus();
    await tester.pump();
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(root.hasPrimaryFocus, isTrue);
    accessory.requestFocus();
    await tester.pump();
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(root.hasPrimaryFocus, isTrue);
  });

  testWidgets('清除或重置撤销待定位错误，不干涉随后窗口变化或用户的滚动位置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 420);
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: flutter.SingleChildScrollView(
            controller: scroll,
            child: Form(
              key: key,
              model: <String, dynamic>{'answer': null},
              rules: const {
                'answer': [RequiredFormRule(message: '请选择')],
              },
              child: const Column(
                children: [
                  SizedBox(height: 610),
                  FormItem(
                    prop: 'answer',
                    growForError: true,
                    child: RadioGroup<String>(child: Radio(value: 'yes')),
                  ),
                  SizedBox(height: 650),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final form = key.currentState!;
    expect(form.submit(), isFalse);
    form.reset();
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    scroll.jumpTo(10);
    await tester.pumpAndSettle();
    expect(scroll.offset, 10);
    tester.view.physicalSize = const Size(420, 320);
    form.clearValidate();
    await tester.pumpAndSettle();
    expect(scroll.offset, 10);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首错的实时区域只落在定位项：不重复读取同名字段，也不保留旧首错', (tester) async {
    final data = <String, dynamic>{'earlier': '完成', 'name': ''};
    final form = await show(
      tester,
      data,
      const [
        FormItem(prop: 'earlier', growForError: true, child: Input()),
        FormItem(prop: 'name', growForError: true, child: Input()),
        FormItem(prop: 'name', growForError: true, child: Input()),
      ],
      rules: const {
        'earlier': [RequiredFormRule(message: '请补充')],
        'name': [RequiredFormRule(message: '请输入姓名')],
      },
    );
    final live = find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion);
    expect(form.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(live, findsNothing, reason: '模型校验不主动播报或定位');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(live, findsOneWidget);
    expect(live.evaluate().single.label, '请输入姓名');
    form.setField('earlier', '');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(live, findsOneWidget);
    expect(live.evaluate().single.label, '请补充');
    form.reset();
    await tester.pump();
    expect(live, findsNothing);
  });

  testWidgets('显式提交才结束组字，先确认全部候选再校验，焦点和输入连接不动', (tester) async {
    final data = <String, dynamic>{'name': '', 'qty': 1};
    final changes = <Object?>[];
    final verified = <Object?>[];
    final form = await show(
      tester,
      data,
      [
        FormItem(
          prop: 'name',
          child: Input(
            autofocus: true,
            onChanged: changes.add,
            inputFormatters: [FilteringTextInputFormatter.deny('!')],
          ),
        ),
        FormItem(
          prop: 'qty',
          child: InputNumber(onChanged: changes.add),
        ),
      ],
      rules: {
        'name': [
          FormRule(
            message: '姓名',
            validator: (_, v) {
              verified.add((v, data['qty']));
              return v != '';
            },
          ),
        ],
      },
    );
    final name = tester.state<InputState>(find.byType(Input));
    final qty = tester.state<InputNumberState>(find.byType(InputNumber));
    qty.debugBuffer.applyInput(0, 1, '3', composing: const TextRange(start: 0, end: 1));
    name.debugBuffer.applyInput(0, 0, '林!', composing: const TextRange(start: 0, end: 2));
    expect(form.validate(), isFalse);
    expect(name.isComposing, isTrue);
    expect(changes, isEmpty);
    expect(form.submit(), isTrue);
    expect(verified, [('', 1), ('林', 3)]);
    expect(name.text, '林');
    expect(name.isComposing || qty.isComposing, isFalse);
    expect(form.errorMessages, isEmpty);
    expect(form.submit(), isTrue);
    expect(changes, ['林', 3]);
    await tester.pumpAndSettle();
    expect(name.focused, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
  });

  testWidgets('数字残稿不沿用旧值；改回相同数字无需多写一次，失焦仍按步长规整', (tester) async {
    final data = <String, dynamic>{'qty': 7};
    final changes = <Object?>[];
    final form = await show(
      tester,
      data,
      [
        FormItem(
          prop: 'qty',
          child: InputNumber(autofocus: true, max: 9, precision: 0, stepStrictly: true, onChanged: changes.add),
        ),
      ],
      rules: const {
        'qty': [RequiredFormRule(message: '请输入数量'), RangeFormRule(max: 9, message: '超出范围')],
      },
    );
    final qty = tester.state<InputNumberState>(find.byType(InputNumber));
    void enter(String raw) => tester.testTextInput.enterText(raw);
    enter('-');
    expect(form.submit(), isFalse);
    expect(form.errorMessages['qty'], '请输入数量');
    expect(qty.text, '-');
    expect(data['qty'], 7);
    enter('-.');
    expect(form.errorMessages, isNotEmpty);
    enter('7.');
    expect(form.errorMessages, isEmpty);
    expect(changes, isEmpty);
    expect(form.submit(), isTrue);
    expect(qty.text, '7.');
    enter('12');
    expect(form.submit(), isFalse);
    expect(form.errorMessages['qty'], '超出范围');
    expect(qty.text, '12');
    enter('8.5');
    expect(form.submit(), isTrue);
    expect(data['qty'], 8.5);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(data['qty'], 9);
    expect(qty.text, '9');
    expect(changes, [12, 8.5, 9]);
  });

  testWidgets('没有必填规则也不能吞掉数字残稿；拒绝非法候选不删除候选和原值', (tester) async {
    final data = <String, dynamic>{'qty': 6};
    final form = await show(tester, data, [const FormItem(prop: 'qty', child: InputNumber())]);
    final qty = tester.state<InputNumberState>(find.byType(InputNumber));
    qty.debugBuffer.applyInput(0, 1, '1e3', composing: const TextRange(start: 0, end: 3));
    expect(form.submit(), isFalse);
    expect(form.errorMessages['qty'], isNotEmpty);
    expect(qty.isComposing, isTrue);
    expect(data['qty'], 6);
    qty.debugBuffer.applyInput(0, 3, '6', composing: const TextRange(start: 0, end: 1));
    expect(form.submit(), isTrue);
    expect(form.errorMessages, isEmpty);
    expect(qty.isComposing, isFalse);
    qty.clear();
    expect(form.submit(), isTrue);
    expect(data['qty'], isNull);
  });

  testWidgets('残稿报错后 Tab 恢复原数；步进到边界也不能让错误残留', (tester) async {
    final data = <String, dynamic>{'qty': 7};
    final changes = <Object?>[];
    final form = await show(tester, data, [
      FormItem(
        prop: 'qty',
        child: InputNumber(autofocus: true, max: 7, onChanged: changes.add),
      ),
      const FormItem(prop: 'name', child: Input()),
    ]);
    final editor = tester.state<InputNumberState>(find.byType(InputNumber));
    tester.testTextInput.enterText('-');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(editor.text, '7');
    expect(form.errorMessages, isEmpty);
    editor.selectAll();
    editor.insertText('.');
    expect(form.submit(), isFalse);
    editor.increase();
    expect(editor.text, '7');
    expect(form.errorMessages, isEmpty);
    expect(changes, isEmpty);
  });

  testWidgets('同名编辑器只报告一次；回调重入不会提前校验，解绑后不会访问已释放字段', (tester) async {
    final data = <String, dynamic>{'name': '一'};
    final changes = <Object?>[];
    final first = FormItem(
      prop: 'name',
      child: Input(
        onChanged: (value) {
          changes.add(value);
          changes.add(key.currentState!.submit());
        },
      ),
    );
    final form = await show(tester, data, [
      first,
      FormItem(
        prop: 'name',
        child: Input(onChanged: changes.add),
      ),
    ]);
    final editors = tester.stateList<InputState>(find.byType(Input)).toList();
    editors[0].debugBuffer.applyInput(0, 1, '二', composing: const TextRange(start: 0, end: 1));
    expect(form.submit(), isTrue);
    expect(changes, ['二', false]);
    await tester.pump();
    expect(editors.last.text, '二');
    editors.last.debugBuffer.applyInput(0, 1, '三', composing: const TextRange(start: 0, end: 1));
    await show(tester, data, [first]);
    expect(editors.last.mounted, isFalse);
    expect(form.submit(), isTrue);
    expect(data['name'], '二');
    expect(changes, ['二', false]);
  });

  testWidgets('较早字段也有错误时先保留无法提交的数字草稿，不因自动换焦偷偷还原旧值', (tester) async {
    final data = <String, dynamic>{'name': '', 'qty': 7};
    final form = await show(
      tester,
      data,
      const [FormItem(prop: 'name', child: Input()), FormItem(prop: 'qty', child: InputNumber(autofocus: true))],
      rules: const {
        'name': [RequiredFormRule(message: '请输入姓名')],
      },
    );
    final name = tester.state<InputState>(find.byType(Input));
    final qty = tester.state<InputNumberState>(find.byType(InputNumber));
    tester.testTextInput.enterText('-');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(qty.focused, isTrue);
    expect(qty.text, '-');
    expect(data['qty'], 7);
    expect(form.errorMessages.keys, unorderedEquals(['name', 'qty']));
    tester.testTextInput.enterText('4');
    expect(form.submit(), isFalse);
    await tester.pumpAndSettle();
    expect(name.focused, isTrue);
    expect(data['qty'], 4);
    expect(form.errorMessages, {'name': '请输入姓名'});
  });

  testWidgets('重置、外部新值优先于未刷新的旧候选；显式值和已解绑的输入框不接收提交', (tester) async {
    final data = <String, dynamic>{'name': '甲'};
    final changes = <String>[];
    final field = FormItem(
      prop: 'name',
      child: Input(onChanged: changes.add),
    );
    final form = await show(tester, data, [
      field,
      const FormItem(
        prop: 'name',
        child: Input(value: '自己'),
      ),
    ]);
    final name = tester.state<InputState>(find.byType(Input).first);
    final other = tester.state<InputState>(find.byType(Input).last);
    void compose(InputState editor) =>
        editor.debugBuffer.applyInput(0, editor.text.length, '乙', composing: const TextRange(start: 0, end: 1));
    compose(name);
    compose(other);
    form.reset();
    expect(form.submit(), isTrue);
    await tester.pump();
    expect(name.text, '甲');
    compose(name);
    form.setField('name', '丙');
    expect(form.submit(), isTrue);
    await tester.pump();
    expect(name.text, '丙');
    expect(other.isComposing, isTrue);
    expect(changes, isEmpty);
    compose(name);
    await show(tester, data, []);
    expect(form.fields, isEmpty);
    expect(form.submit(), isTrue);
    expect(data['name'], '丙');
  });
}
