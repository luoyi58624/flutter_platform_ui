import 'package:material2_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

void main() {
  Finder action(String label) => find.byWidgetPredicate((w) => w is M2IconButton && w.tooltip == label);
  Finder frame() =>
      find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.semantics?.properties.textField == true);

  testWidgets('窄栏和双倍字号下保留居中编辑区域，RTL 两端动作与步进口径不互换', (tester) async {
    final key = GlobalKey<InputNumberState>();
    final changes = <num?>[];
    for (final width in [88.0, 124.0, 184.0]) {
      await tester.pumpWidget(
        M2TestHost.build(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: width,
              child: M2InputNumber(
                key: key,
                value: .1,
                step: .1,
                precision: 2,
                max: .4,
                unit: 'kg',
                themeData: const M2InputThemeData(compact: true),
                onChanged: changes.add,
              ),
            ),
          ),
          direction: .rtl,
          brightness: .dark,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final increase = tester.getRect(action('增加'));
      final decrease = tester.getRect(action('减少'));
      expect(increase.left, tester.getRect(frame()).left);
      expect(decrease.right, tester.getRect(frame()).right);
      expect(decrease.left - increase.right, greaterThanOrEqualTo(width / 3 - .01));
      expect(tester.getSize(frame()).height, 56);
      await tester.tap(action('增加'));
      await tester.pumpAndSettle();
    }
    expect(changes, [.2, .3, .4]);
    expect(key.currentState!.text, '0.40');
    expect(tester.widget<M2IconButton>(action('增加')).disabled, isTrue);
  });

  testWidgets('默认尺寸、单位和独立按钮还原旧步进效果，到达边界只回调一次', (tester) async {
    final changes = <num?>[];
    final key = GlobalKey<InputNumberState>();
    var taps = 0;
    await tester.pumpWidget(
      M2TestHost.build(
        M2InputNumber(key: key, value: 2, min: 1, max: 3, unit: 'kg', onChanged: changes.add, onPressed: (_) => taps++),
      ),
    );
    expect(tester.getSize(frame()), Size(184, 44));
    expect(key.currentState!.text, '2');
    await tester.tap(action('增加'));
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 3);
    expect(changes, [3]);
    expect(taps, 0);
    expect(tester.widget<M2IconButton>(action('增加')).disabled, isTrue);
    await tester.tap(action('增加'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(changes, [3]);
    await tester.tap(action('减少'));
    await tester.pumpAndSettle();
    expect(changes, [3, 2]);
  });

  testWidgets('十进制严格步进与键盘共用基础规则，按按钮后保留主焦点和输入法', (tester) async {
    final model = ValueNotifier<num?>(.15);
    final focus = FocusNode();
    final key = GlobalKey<InputNumberState>();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      M2TestHost.build(
        M2InputNumber(key: key, modelValue: model, focusNode: focus, step: .1, stepStrictly: true, precision: 2),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.tap(action('增加'));
    await tester.pumpAndSettle();
    expect(model.value, .3);
    expect(key.currentState!.text, '0.30');
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(model.value, .2);
    expect(key.currentState!.text, '0.20');
  });

  testWidgets('表单、空值和草稿规范化由基础状态负责，填充主题与显式 false 可覆盖', (tester) async {
    final data = <String, dynamic>{'amount': 2};
    final key = GlobalKey<InputNumberState>();
    final form = GlobalKey<M2FormState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      M2TestHost.build(
        Div(
          style: Style(vars: {M2InputThemeData: M2InputThemeData(filled: true)}),
          child: M2Form(
            key: form,
            model: data,
            rules: {
              'amount': [RequiredFormRule(message: '请输入数值')],
            },
            child: M2FormItem(
              prop: 'amount',
              child: M2InputNumber(
                key: key,
                focusNode: focus,
                precision: 2,
                themeData: M2InputThemeData(filled: false),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<Div>(frame()).style!.bgColor, Color(0x00000000));
    focus.requestFocus();
    await tester.pump();
    key.currentState!.selectAll();
    key.currentState!.insertText('1.');
    await tester.pump();
    expect(key.currentState!.text, '1.');
    expect(data['amount'], 1);
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(key.currentState!.text, '1.00');
    key.currentState!.clear();
    await tester.pumpAndSettle();
    expect(data['amount'], isNull);
    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '请输入数值'), findsOneWidget);
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.text, '2.00');
  });

  testWidgets('只读与禁用不能步进，隐藏按钮时仍可键盘调节且 RTL 不改变加减含义', (tester) async {
    final key = GlobalKey<InputNumberState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(M2TestHost.build(M2InputNumber(key: key, value: 2, readOnly: true), direction: .rtl));
    expect(tester.widget<M2IconButton>(action('增加')).disabled, isTrue);
    await tester.tap(action('减少'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 2);
    await tester.pumpWidget(
      M2TestHost.build(
        M2InputNumber(key: key, value: 2, controls: false, focusNode: focus),
        direction: .rtl,
      ),
    );
    expect(find.byType(M2IconButton), findsNothing);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 3);
    await tester.pumpWidget(M2TestHost.build(M2InputNumber(key: key, value: 4, disabled: true)));
    expect(tester.widget<M2IconButton>(action('增加')).disabled, isTrue);
    expect(key.currentState!.value, 4);
  });
}
