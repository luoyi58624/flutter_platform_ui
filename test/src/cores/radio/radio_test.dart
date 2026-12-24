import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

class _Preset extends Components {
  @override
  WidgetBuilder get radioBuilder =>
      (context) => Text(Div.of(context).isSelected ? '已选' : '未选');
}

void main() {
  final radio = find.byType(Radio);
  const size = Style(width: 32, height: 32);

  testWidgets('装饰回调保留点击、焦点和语义入口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <bool>[];
    Div? decorated;
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Radio(
            focusNode: focus,
            style: size,
            onChanged: values.add,
            itemBuilder: (item) {
              decorated = item;
              return Padding(padding: EdgeInsets.all(4), child: item);
            },
          ),
        ),
      ),
    );
    expect(decorated!.semantics!.properties.toggled, isFalse);
    await tester.tap(radio);
    await tester.pump();
    expect(values, [true]);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(values, [true, false]);
    expect(decorated!.semantics!.properties.toggled, isFalse);
  });

  testWidgets('预设读取自身选中态，局部 builder 优先，禁用仍显示外部模型', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    final changes = <bool>[];
    Widget host({bool disabled = false}) => ElTestApp(
      home: ComponentProvider(
        components: _Preset(),
        child: Center(
          child: Radio(
            modelValue: model,
            onChanged: changes.add,
            style: size,
            disabled: disabled,
            builder: disabled ? (context) => Text(Div.of(context).isDisabled ? '禁用' : '可用') : null,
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
      ElTestApp(
        home: Center(
          child: Radio(style: size, onChanged: changes.add),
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
    Widget host(bool required) => ElTestApp(
      home: RadioGroup<String>(
        modelValue: model,
        required: required,
        child: const Center(child: Radio(style: size)),
      ),
    );
    await tester.pumpWidget(host(true));
    final group = RadioGroup.of(tester.element(radio), listen: false);
    await tester.tap(radio);
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(radio).semantics!.properties.toggled, isTrue);
    expect(group.modelValue, 'A');
    group.modelValue = 'A';
    expect(model.value, 'A');
    await tester.pumpWidget(host(false));
    group.modelValue = 'A';
    expect(model.value, isNull);
  });

  testWidgets('分组读写表单字段，重置不触发 onChanged', (tester) async {
    final data = <String, dynamic>{'size': 1};
    final changes = <int?>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Form(
          model: data,
          child: FormItem(
            prop: 'size',
            child: RadioGroup<int>(
              onChanged: changes.add,
              child: Builder(builder: (context) => Text(RadioGroup.of(context).modelValue)),
            ),
          ),
        ),
      ),
    );
    final label = find.byType(Text);
    expect(tester.widget<Text>(label).data, 1);
    RadioGroup.of(tester.element(label), listen: false).modelValue = 2;
    await tester.pump();
    expect(data['size'], 2);
    expect(tester.widget<Text>(label).data, 2);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(tester.widget<Text>(label).data, 1);
    expect(changes, [2]);
  });
}
