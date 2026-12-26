import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final checkbox = find.byType(Checkbox);
  const size = Style(width: 28, height: 28);

  testWidgets('装饰与外部焦点不会替换半选和键盘入口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <bool>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Checkbox(
            focusNode: focus,
            style: size,
            indeterminate: true,
            onChanged: changes.add,
            itemBuilder: (item) => Padding(padding: EdgeInsets.all(4), child: item),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(changes, [true]);
    expect(focus.hasPrimaryFocus, isTrue);
    final item = find.descendant(of: checkbox, matching: find.byType(Div)).first;
    expect(tester.renderObject<RenderDiv>(item).semantics!.properties.mixed, isTrue);
  });

  testWidgets('半选时向外观和读屏传递混合态，无论底层值如何都只确认一次', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    final changes = <bool>[];
    Widget host({bool mixed = true, bool disabled = false}) => ElTestApp(
      home: Center(
        child: Checkbox(
          style: size,
          modelValue: model,
          disabled: disabled,
          indeterminate: mixed,
          onChanged: changes.add,
          builder: (context, checked) => Text(checked == null ? '半选' : (checked ? '全选' : '未选')),
        ),
      ),
    );
    await tester.pumpWidget(host());
    expect(tester.widget<Text>(find.byType(Text)).data, '半选');
    expect(tester.renderObject<RenderDiv>(checkbox).semantics!.properties.mixed, isTrue);
    await tester.tap(checkbox);
    await tester.pump();
    expect(model.value, isTrue);
    expect(changes, [true]);
    tester.renderObject<RenderDiv>(checkbox).semantics!.properties.onTap!();
    expect(changes, [true, true]);
    await tester.pumpWidget(host(mixed: false));
    expect(tester.widget<Text>(find.byType(Text)).data, '全选');
    await tester.tap(checkbox);
    await tester.pump();
    expect(model.value, isFalse);
    await tester.pumpWidget(host(disabled: true));
    expect(tester.renderObject<RenderDiv>(checkbox).semantics!.properties.onTap, isNull);
    await tester.tap(checkbox, warnIfMissed: false);
    expect(changes, [true, true, false]);
  });

  testWidgets('分组按上下限增删，替换列表不修改原值，独立控件不会自动加入分组', (tester) async {
    final model = ValueNotifier<List<String>>(const ['A']);
    addTearDown(model.dispose);
    final changes = <List<String>>[];
    await tester.pumpWidget(
      ElTestApp(
        home: CheckboxGroup<String>(
          min: 1,
          max: 2,
          modelValue: model,
          onChanged: changes.add,
          child: const Center(child: Checkbox(style: size)),
        ),
      ),
    );
    final group = CheckboxGroup.of(tester.element(checkbox), listen: false);
    await tester.tap(checkbox);
    await tester.pump();
    expect(group.disabledRemove, isTrue);
    group.modelValue = 'A';
    expect(changes, isEmpty);
    group.modelValue = 'B';
    expect(group.disabledAdd, isTrue);
    group.addElement('C');
    group.addElement('B');
    expect(model.value, ['A', 'B']);
    group.removeElement('A');
    group.modelValue = ['C'];
    expect(changes, [
      ['A', 'B'],
      ['B'],
      ['C'],
    ]);
    model.value = ['A'];
    await tester.pump();
    expect(group.hasElement('A'), isTrue);
  });

  testWidgets('分组从表单读取动态列表，写入和重置同步更新子树', (tester) async {
    final data = <String, dynamic>{
      'items': <dynamic>[1],
    };
    await tester.pumpWidget(
      ElTestApp(
        home: Form(
          model: data,
          child: FormItem(
            prop: 'items',
            child: CheckboxGroup<int>(
              child: Builder(builder: (context) => Text(CheckboxGroup.of(context).modelValue.length)),
            ),
          ),
        ),
      ),
    );
    final label = find.byType(Text);
    final group = CheckboxGroup.of(tester.element(label), listen: false);
    expect(group.modelValue, isA<List<int>>());
    group.addElement(2);
    await tester.pump();
    expect(data['items'], [1, 2]);
    expect(tester.widget<Text>(label).data, 2);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(group.modelValue, [1]);
    expect(tester.widget<Text>(label).data, 1);
  });
}
