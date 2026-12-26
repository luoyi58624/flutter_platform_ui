import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final control = find.byType(Switch);
  const style = Style(width: 42, height: 24);

  testWidgets('异步切换保留焦点，只提交一次，等待时不响应重复点击和空格', (tester) async {
    final model = ValueNotifier(false);
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    final pending = Completer<void>();
    final calls = <bool>[];
    late (bool, bool) state;
    Div? decorated;
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Switch(
            modelValue: model,
            focusNode: focus,
            style: style,
            itemBuilder: (item) {
              decorated = item;
              return item;
            },
            onChanged: (next) {
              calls.add(next);
              return pending.future;
            },
            builder: (context, loading) {
              state = (Div.of(context).isSelected, loading);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(state, (false, true));
    expect(decorated!.semantics!.properties.enabled, isFalse);
    expect(decorated!.semantics!.properties.onTap, isNull);
    expect(model.value, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.tap(control);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, [true]);
    pending.complete();
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(state, (true, false));
    expect(decorated!.semantics!.properties.enabled, isTrue);
    expect(calls, [true]);
  });

  testWidgets('请求失败保留原值，切换模型后丢弃旧请求', (tester) async {
    final first = ValueNotifier(false), second = ValueNotifier(false);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    var pending = Completer<void>();
    Widget host(ValueNotifier<bool> model) => ElTestApp(
      home: Center(
        child: Switch(style: style, modelValue: model, onChanged: (_) => pending.future),
      ),
    );
    await tester.pumpWidget(host(first));
    await tester.tap(control);
    pending.completeError(StateError('保存失败'));
    await tester.pump();
    expect(tester.takeException(), isA<StateError>());
    expect(first.value, isFalse);
    pending = Completer<void>();
    await tester.tap(control);
    await tester.pumpWidget(host(second));
    pending.complete();
    await tester.pumpAndSettle();
    expect([first.value, second.value], [false, false]);
  });

  testWidgets('表单接管开关，读屏切换写入字段，重置不触发回调', (tester) async {
    final model = <String, dynamic>{'sync': true};
    final calls = <bool>[];
    await tester.pumpWidget(
      ElTestApp(
        home: Form(
          model: model,
          child: FormItem(
            prop: 'sync',
            child: Switch(style: style, onChanged: calls.add),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(control);
    expect(render.semantics!.properties.toggled, isTrue);
    render.semantics!.properties.onTap!();
    await tester.pump();
    expect(model['sync'], isFalse);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(render.semantics!.properties.toggled, isTrue);
    expect(calls, [false]);
  });
}
