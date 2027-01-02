import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final box = find.byWidgetPredicate((w) => w is Checkbox);
  const marker = SizedBox(width: 13, height: 11);

  testWidgets('自绘标记直接决定尺寸，标签紧邻且与标记共用热区', (tester) async {
    const caption = SizedBox(width: 29, height: 15);
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: Div(
            style: const .new(vars: {Tokens.checkbox: Style(minWidth: 160, padding: .all(16))}),
            child: Checkbox.rawToggle(
              modelValue: model,
              label: caption,
              builder: (context, checked) {
                expect(Div.of(context).isSelected, checked);
                return marker;
              },
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(box), const Size(42, 15));
    expect(tester.getTopRight(find.byWidget(marker)).dx, tester.getTopLeft(find.byWidget(caption)).dx);
    await tester.tapAt(tester.getCenter(find.byWidget(caption)));
    await tester.pump();
    expect(model.value, isTrue);
    await tester.tapAt(tester.getCenter(find.byWidget(marker)));
    await tester.pump();
    expect(model.value, isFalse);
  });

  testWidgets('手动半选共用空格和读屏入口，禁用时保留标记与样式', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <bool>[];
    Widget page({bool disabled = false}) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: Checkbox.rawToggle(
          indeterminate: true,
          focusNode: focus,
          disabled: disabled,
          style: const .new(padding: .all(2)),
          onChanged: changes.add,
          builder: (context, checked) {
            expect(checked, isNull);
            expect(Div.of(context).isDisabled, disabled);
            return marker;
          },
        ),
      ),
    );
    await tester.pumpWidget(page());
    final surface = tester.renderObject<RenderDiv>(box);
    expect(surface.size, const Size(17, 15));
    expect(surface.semantics!.properties.mixed, isTrue);
    final activate = surface.semantics!.properties.onTap!;
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    activate();
    expect(changes, [true, true]);
    await tester.pumpWidget(page(disabled: true));
    expect(surface.semantics!.properties.onTap, isNull);
    activate();
    expect(changes, hasLength(2));
  });

  testWidgets('自绘组选项和全选按业务值同步三态及最少选择限制', (tester) async {
    final model = ValueNotifier<List<String>>(['a']);
    addTearDown(model.dispose);
    bool? all;
    await tester.pumpWidget(
      Center(
        child: CheckboxGroup<String>(
          modelValue: model,
          min: 1,
          child: Column(
            mainAxisSize: .min,
            children: [
              Checkbox.rawIndeterminate(
                const ['a', 'b'],
                builder: (_, state) {
                  all = state;
                  return marker;
                },
              ),
              for (final value in ['a', 'b']) Checkbox.raw(value: value, builder: (_, _) => marker),
            ],
          ),
        ),
      ),
    );
    final head = tester.renderObject<RenderDiv>(box.first);
    expect(all, isNull);
    expect(head.semantics!.properties.mixed, isTrue);
    expect(tester.renderObject<RenderDiv>(box.at(1)).semantics!.properties.onTap, isNull);
    await tester.tap(box.first);
    await tester.pump();
    expect(model.value, ['a', 'b']);
    expect(all, isTrue);
    expect(head.semantics!.properties.onTap, isNull);
    await tester.tap(box.last);
    await tester.pump();
    expect(model.value, ['a']);
    expect(all, isNull);
    model.value = [];
    await tester.pump();
    expect(all, isFalse);
  });

  testWidgets('普通和自绘构造切换时保留同一表单绑定，重置仍生效', (tester) async {
    final data = <String, dynamic>{'gift': true};
    Widget page(Checkbox child) => ElTestApp(
      home: Form(
        model: data,
        child: FormItem(
          prop: 'gift',
          child: Center(child: child),
        ),
      ),
    );
    await tester.pumpWidget(page(const .toggle()));
    final state = tester.state<CheckboxState>(box);
    await tester.pumpWidget(page(.rawToggle(builder: (_, _) => marker)));
    expect(tester.state(box), same(state));
    expect(state.checkState, isTrue);
    await tester.tap(box);
    await tester.pump();
    expect(data['gift'], isFalse);
    await tester.pumpWidget(page(const .toggle()));
    expect(tester.state(box), same(state));
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(state.checkState, isTrue);
  });
}
