import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final radio = find.byType(Radio);
  const size = Style(width: 32, height: 32);

  testWidgets('默认单选框有独立热区，文字和圆点共用同一个开关', (tester) async {
    await tester.pumpWidget(
      App(
        child: const Directionality(
          textDirection: .rtl,
          child: Center(child: Radio.toggle(label: '选项')),
        ),
      ),
    );
    final label = find.byWidgetPredicate((w) => w is Div && w.child == '选项');
    final mark = find.byWidgetPredicate((w) => w is Div && w.style?.border != null);
    final props = tester.renderObject<RenderDiv>(radio);
    expect(tester.getCenter(mark).dx, greaterThan(tester.getCenter(label).dx));
    final initial = tester.widget<Div>(mark).style!.border;
    final dot = find.descendant(of: mark, matching: find.byType(Div));
    expect(dot, findsNothing);
    await tester.tap(label);
    await tester.pump();
    expect(props.semantics!.properties.toggled, isTrue);
    expect(tester.widget<Div>(mark).style!.border, isNot(initial));
    expect(tester.getCenter(dot), tester.getCenter(mark));
    expect(tester.getSize(dot).width, lessThan(tester.getSize(mark).width));
    await tester.tapAt(tester.getCenter(mark));
    await tester.pump();
    expect(props.semantics!.properties.toggled, isFalse);
    expect(dot, findsNothing);
    await tester.pumpWidget(
      App(
        child: const Directionality(
          textDirection: .ltr,
          child: Center(child: Radio.toggle()),
        ),
      ),
    );
    expect(tester.getSize(radio), const Size.square(32));
  });

  testWidgets('改选依照最新视觉顺序；节点换绑、移除、外部跳过遍历和独立控件均不篡改焦点', (tester) async {
    final nodes = List.generate(7, (index) => FocusNode(skipTraversal: index == 4));
    for (final node in nodes) {
      addTearDown(node.dispose);
    }
    final selection = ValueNotifier<int?>(1);
    addTearDown(selection.dispose);
    final changes = <int?>[];
    Widget host(List<int> layout, {bool replace = false}) => App(
      child: ElTestApp(
        home: Center(
          child: Row(
            mainAxisSize: .min,
            children: [
              Button(focusNode: nodes[0], style: size, onTap: (_) {}),
              RadioGroup<int>(
                modelValue: selection,
                onChanged: changes.add,
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    for (final id in layout)
                      Radio<int>(
                        key: ValueKey(id),
                        value: id,
                        style: size,
                        focusNode: nodes[replace && id == 2 ? 5 : id],
                      ),
                  ],
                ),
              ),
              Button(focusNode: nodes[6], style: size, onTap: (_) {}),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(host([1, 2, 3, 4]));
    nodes.first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nodes[1].hasPrimaryFocus, isTrue);

    await tester.pumpWidget(host([1, 4, 3, 2], replace: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes[3].hasPrimaryFocus, isTrue);
    expect(changes, [3]);
    await tester.pumpWidget(host([3, 2, 4], replace: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(nodes[5].hasPrimaryFocus, isTrue);
    expect(changes, [3, 2]);

    selection.value = 3;
    await tester.pump();
    expect(changes, [3, 2, 3], reason: '外部改双向模型照常通知一次');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nodes[6].hasPrimaryFocus, isTrue);
    expect(changes, [3, 2, 3], reason: '离组不重新激活任何一项');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(nodes[4].skipTraversal, isTrue);
    expect(nodes[2].canRequestFocus, isTrue);
  });

  testWidgets('外层装饰保留点击、焦点和语义入口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <bool>[];
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: Padding(
              padding: const .all(4),
              child: Radio.toggle(focusNode: focus, style: size, onChanged: values.add),
            ),
          ),
        ),
      ),
    );
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.toggled, isFalse);
    await tester.tap(radio);
    await tester.pump();
    expect(values, [true]);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(values, [true, false]);
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.toggled, isFalse);
  });

  testWidgets('实例 builder 读取自身选中态，禁用仍显示外部模型', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    final changes = <bool>[];
    Widget host({bool disabled = false}) => App(
      child: ElTestApp(
        home: Center(
          child: Radio.toggle(
            modelValue: model,
            onChanged: changes.add,
            style: size,
            disabled: disabled,
            builder: disabled
                ? (context) => Text(Div.of(context).isDisabled ? '禁用' : '可用')
                : (context) => Text(Div.of(context).isSelected ? '已选' : '未选'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host());
    expect(tester.widget<Text>(find.byType(Text)).data, '未选');
    await tester.tap(radio);
    await tester.pump();
    expect(model.value, isTrue);
    expect(tester.widget<Text>(find.byType(Text)).data, '已选');
    await tester.pumpWidget(host(disabled: true));
    expect(tester.widget<Text>(find.byType(Text)).data, '禁用');
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.onTap, isNull);
    await tester.tap(radio, warnIfMissed: false);
    expect(changes, [true]);
    model.value = false;
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.toggled, isFalse);
  });

  testWidgets('独立 Radio 仅在空格松开时切换，读屏激活走同一条路径', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: Radio.toggle(style: size, onChanged: changes.add),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(changes, isEmpty);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(changes, [true]);
    tester.renderObject<RenderDiv>(radio).semantics!.properties.onTap!();
    expect(changes, [true, false]);
  });

  testWidgets('Radio 不隐式绑定分组，允许取消时重复选值写回 null', (tester) async {
    final model = ValueNotifier<String?>('A');
    addTearDown(model.dispose);
    Widget host(bool required) => App(
      child: ElTestApp(
        home: RadioGroup<String>(
          modelValue: model,
          required: required,
          child: const Center(child: Radio.toggle(style: size)),
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    final group = RadioGroup.of(tester.element(radio));
    await tester.tap(radio);
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.toggled, isTrue);
    expect(group.value, 'A');
    group.setValue('A');
    expect(model.value, 'A');
    await tester.pumpWidget(host(false));
    group.setValue('A');
    expect(model.value, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    group.setValue('B');
    expect(model.value, isNull);
  });

  testWidgets('分组读写表单字段，重置不触发 onChanged', (tester) async {
    final data = <String, dynamic>{'size': 1};
    final changes = <int?>[];
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Form(
            model: data,
            child: FormItem(
              prop: 'size',
              child: RadioGroup<int>(
                onChanged: changes.add,
                child: Builder(builder: (context) => Text(RadioGroup.of(context).value)),
              ),
            ),
          ),
        ),
      ),
    );
    final label = find.byType(Text);
    expect(tester.widget<Text>(label).data, 1);
    RadioGroup.of(tester.element(label)).setValue(2);
    await tester.pump();
    expect(data['size'], 2);
    expect(tester.widget<Text>(label).data, 2);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(tester.widget<Text>(label).data, 1);
    expect(changes, [2]);
  });

  testWidgets('128 个单选只重建新旧选项；完整订阅与 required 变化不漏通知', (tester) async {
    final model = ValueNotifier<int?>(17);
    addTearDown(model.dispose);
    final built = <int>[];
    var all = 0;
    final rows = Column(
      children: [
        for (var i = 0; i < 128; i++)
          Builder(
            builder: (context) {
              RadioGroup.of(context, option: i);
              built.add(i);
              return const SizedBox.shrink();
            },
          ),
        Builder(
          builder: (context) {
            RadioGroup.of(context);
            all++;
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    Widget group(bool required) => App(
      child: ElTestApp(
        home: RadioGroup<int>(modelValue: model, required: required, child: rows),
      ),
    );
    await tester.pumpWidget(group(true));
    final before = all;
    built.clear();
    await tester.pumpWidget(group(true));
    expect(built, isEmpty);
    expect(all, before);
    model.value = 63;
    await tester.pump();
    expect(built, unorderedEquals([17, 63]));
    expect(all, before + 1);
    built.clear();
    await tester.pumpWidget(group(false));
    expect(built.length, 128);
    built.clear();
    model.value = null;
    await tester.pump();
    expect(built, [63]);
  });

  testWidgets('同一节点切换模式时，布尔业务值、独立选中态和组值互不串用', (tester) async {
    final selected = ValueNotifier<bool?>(false);
    addTearDown(selected.dispose);
    Widget host(bool grouped) => App(
      child: ElTestApp(
        home: RadioGroup<bool>(
          modelValue: selected,
          child: Center(
            child: grouped ? Radio(value: true, style: size) : Radio<bool>.toggle(style: size),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host(false));
    final control = find.byType(Radio<bool>);
    await tester.tap(control);
    await tester.pump();
    final render = tester.renderObject<RenderDiv>(control);
    expect(render.semantics!.properties.toggled, isTrue);
    await tester.pumpWidget(host(true));
    expect(render.semantics!.properties.checked, isFalse);
    await tester.tap(control);
    await tester.pump();
    expect(render.semantics!.properties.checked, isTrue);
    await tester.pumpWidget(host(false));
    expect(render.semantics!.properties.toggled, isFalse);
  });
}
