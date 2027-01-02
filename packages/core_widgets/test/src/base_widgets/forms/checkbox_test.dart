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

  testWidgets('默认方框可点文字切换，半选显示矢量横线，自绘不叠加默认标记', (tester) async {
    final icons = PlatformIcons.current;
    final check = find.byWidget(icons.check as Icon);
    final mixed = find.byWidget(icons.remove as Icon);
    Widget host(Checkbox box) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: Div(style: const Components().style, child: box),
      ),
    );
    await tester.pumpWidget(host(const .toggle(label: '选择')));
    expect(tester.getSize(checkbox).height, greaterThanOrEqualTo(32));
    expect(check, findsNothing);
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == '选择'));
    await tester.pump();
    expect(check, findsOneWidget);
    await tester.pumpWidget(host(const .toggle(indeterminate: true)));
    expect(check, findsNothing);
    expect(tester.getCenter(mixed), tester.getCenter(checkbox));
    await tester.pumpWidget(
      host(
        .toggle(
          value: true,
          style: const .new(minWidth: 0, minHeight: 0),
          builder: (_, _) => const SizedBox.square(dimension: 24),
        ),
      ),
    );
    expect(find.byType(Icon), findsNothing);
    expect(tester.getSize(checkbox), const Size.square(24));
  });

  testWidgets('装饰与外部焦点不会替换半选和键盘入口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <bool>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Padding(
            padding: const .all(4),
            child: Checkbox.toggle(focusNode: focus, style: size, indeterminate: true, onChanged: changes.add),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, isEmpty);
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
        child: Checkbox.toggle(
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
          child: const Center(child: Checkbox.toggle(style: size)),
        ),
      ),
    );
    final group = CheckboxGroup.of(tester.element(checkbox), listen: false);
    await tester.tap(checkbox);
    await tester.pump();
    expect(group.disabledRemove, isTrue);
    expect(group.isLimited('A'), isTrue);
    expect(group.isLimited('B'), isFalse);
    group.toggleElement('A');
    expect(changes, isEmpty);
    group.toggleElement('B');
    expect(group.disabledAdd, isTrue);
    expect(group.isLimited('A'), isFalse);
    expect(group.isLimited('C'), isTrue);
    group.addElement('C');
    group.addElement('B');
    expect(model.value, ['A', 'B']);
    group.removeElement('A');
    group.setValue(['C']);
    expect(() => group.setValue([42]), throwsA(isA<TypeError>()));
    expect(model.value, ['C']);
    expect(changes, [
      ['A', 'B'],
      ['B'],
      ['C'],
    ]);
    model.value = ['A'];
    await tester.pump();
    expect(group.hasElement('A'), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(group.toggleElement('B'), isNull);
    group.setValue(['C']);
    group.clear();
    expect(model.value, ['A']);
    expect(changes.length, 4);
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
              child: Builder(builder: (context) => Text(CheckboxGroup.of(context).value.length)),
            ),
          ),
        ),
      ),
    );
    final label = find.byType(Text);
    final group = CheckboxGroup.of(tester.element(label), listen: false);
    expect(group.value, isA<List<int>>());
    group.addElement(2);
    await tester.pump();
    expect(data['items'], [1, 2]);
    expect(tester.widget<Text>(label).data, 2);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(group.value, [1]);
    expect(tester.widget<Text>(label).data, 1);
  });

  testWidgets('多选按成员增减刷新，仅在跨越上下限时更新对应可用性', (tester) async {
    final model = ValueNotifier<List<int>>([0, 1]);
    addTearDown(model.dispose);
    final built = <int>[];
    var all = 0;
    await tester.pumpWidget(
      ElTestApp(
        home: CheckboxGroup<int>(
          modelValue: model,
          min: 1,
          max: 4,
          child: Column(
            children: [
              for (var i = 0; i < 5; i++)
                Builder(
                  builder: (context) {
                    CheckboxGroup.of(context, option: i);
                    built.add(i);
                    return const SizedBox.shrink();
                  },
                ),
              Builder(
                builder: (context) {
                  CheckboxGroup.of(context);
                  all++;
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    );
    Future<void> change(List<int> next, List<int> dirty) async {
      final count = all;
      built.clear();
      model.value = next;
      await tester.pump();
      expect(built, unorderedEquals(dirty), reason: 'next=$next');
      expect(all, count + 1);
    }

    await change([0, 1, 2], [2]);
    await change([0, 1, 2, 3], [3, 4]);
    await change([3, 2, 1, 0], []);
    await change([2, 3], [0, 1, 4]);
    await change([3], [2, 3]);
    await change([0, 3], [0, 3]);
  });

  testWidgets('全选按业务值判断半选，点击一次只通知一次，清空后普通选项仍可切换', (tester) async {
    final model = ValueNotifier<List<int>>(const [1, 1, 9]);
    addTearDown(model.dispose);
    final changes = <List<int>>[];
    await tester.pumpWidget(
      ElTestApp(
        home: CheckboxGroup<int>(
          modelValue: model,
          onChanged: changes.add,
          child: const Column(
            children: [
              Checkbox.indeterminate([1, 2, 2], label: '全选'),
              Checkbox(value: 1, label: '相同标签'),
              Checkbox(value: 2, label: '相同标签'),
            ],
          ),
        ),
      ),
    );
    final items = find.byType(Checkbox<int>);
    final all = tester.renderObject<RenderDiv>(items.first);
    expect(all.semantics!.properties.mixed, isTrue);
    await tester.tap(items.first);
    await tester.pump();
    expect(model.value, [1, 2]);
    expect(all.semantics!.properties.checked, isTrue);
    expect(all.semantics!.properties.mixed, isFalse);
    all.semantics!.properties.onTap!();
    await tester.pump();
    expect(model.value, isEmpty);
    expect(all.semantics!.properties.checked, isFalse);
    expect(all.semantics!.properties.mixed, isFalse);
    await tester.tap(items.last);
    await tester.pump();
    expect(all.semantics!.properties.mixed, isTrue);
    expect(changes, [
      [1, 2],
      <int>[],
      [2],
    ]);
  });

  testWidgets('列表可以作为单项，动态全选仍按组的 T 写回', (tester) async {
    const item = [1, 2];
    final model = ValueNotifier<List<List<int>>>([]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: CheckboxGroup<List<int>>(
          modelValue: model,
          child: const Checkbox.indeterminate(<dynamic>[item, item], label: '全选'),
        ),
      ),
    );
    final all = find.byType(Checkbox<dynamic>);
    final group = CheckboxGroup.of(tester.element(all), listen: false);
    expect(group.toggleElement(item), isTrue);
    expect(model.value.single, same(item));
    expect(group.toggleElement(item), isFalse);
    expect(model.value, isEmpty);
    await tester.tap(all);
    expect(model.value.single, same(item));
  });

  testWidgets('全选不能清空有下限的分组，空选项列表不响应', (tester) async {
    await tester.pumpWidget(
      const ElTestApp(
        home: CheckboxGroup<int>(
          value: [1, 2],
          min: 1,
          child: Column(
            children: [
              Checkbox.indeterminate([1, 2], label: '全选'),
              Checkbox.indeterminate(<int>[], label: '空'),
            ],
          ),
        ),
      ),
    );
    final items = find.byType(Checkbox<int>);
    final all = tester.renderObject<RenderDiv>(items.first);
    final empty = tester.renderObject<RenderDiv>(items.last);
    expect(all.semantics!.properties.checked, isTrue);
    expect(empty.semantics!.properties.checked, isFalse);
    expect(all.semantics!.properties.onTap, isNull);
    expect(empty.semantics!.properties.onTap, isNull);
  });

  testWidgets('同一个节点由独立模式转为分组时以组值为准', (tester) async {
    Widget host(bool grouped) => ElTestApp(
      home: CheckboxGroup<int>(
        child: Center(
          child: grouped
              ? const Checkbox(value: 1, style: size)
              : const Checkbox<int>.toggle(style: size, value: false),
        ),
      ),
    );
    await tester.pumpWidget(host(false));
    final control = find.byType(Checkbox<int>);
    await tester.tap(control);
    await tester.pump();
    final render = tester.renderObject<RenderDiv>(control);
    expect(render.semantics!.properties.checked, isTrue);
    await tester.pumpWidget(host(true));
    expect(render.semantics!.properties.checked, isFalse);
    await tester.pumpWidget(host(false));
    expect(render.semantics!.properties.checked, isFalse);
  });

  testWidgets('外部列表含重复项时按可选成员计数，不能删除最后一个成员', (tester) async {
    final raw = ['A', 'A'];
    final model = ValueNotifier<List<String>>(raw);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      ElTestApp(
        home: CheckboxGroup<String>(
          modelValue: model,
          min: 1,
          max: 2,
          child: const Checkbox.toggle(style: size),
        ),
      ),
    );
    final group = CheckboxGroup.of(tester.element(checkbox), listen: false);
    expect(group.disabledRemove, isTrue);
    expect(group.disabledAdd, isFalse);
    expect(group.toggleElement('A'), isNull);
    expect(group.toggleElement('B'), isTrue);
    expect(model.value, ['A', 'A', 'B']);
    expect(group.disabledAdd, isTrue);
    expect(group.toggleElement('A'), isFalse);
    expect(model.value, ['B']);
    expect(group.disabledRemove, isTrue);
    expect(raw, ['A', 'A']);
    await tester.pump();
  });
}
