import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder action(String label) => find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label);
  Finder frame() =>
      find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.semantics?.properties.textField == true);

  testWidgets('窄栏和双倍字号下保留居中编辑区域，RTL 两端动作与步进口径不互换', (tester) async {
    final key = GlobalKey<InputNumberState>();
    final changes = <num?>[];
    final model = ValueNotifier<num?>(.1);
    addTearDown(model.dispose);
    for (final width in [88.0, 124.0, 184.0]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: width,
              child: InputNumber(
                key: key,
                modelValue: model,
                step: .1,
                precision: 2,
                max: .4,
                unit: 'kg',
                themeData: const AndroidInputThemeData(compact: true),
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
    expect(tester.widget<IconButton>(action('增加')).disabled, isTrue);
  });

  testWidgets('普通数字框与按钮同高，步进按钮独立命中，到达边界只回调一次', (tester) async {
    final changes = <num?>[];
    final key = GlobalKey<InputNumberState>();
    final model = ValueNotifier<num?>(2);
    addTearDown(model.dispose);
    var taps = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        InputNumber(
          key: key,
          modelValue: model,
          min: 1,
          max: 3,
          unit: 'kg',
          onChanged: changes.add,
          onPressed: (_) => taps++,
        ),
      ),
    );
    expect(tester.getSize(frame()), const Size(144, 36));
    expect(tester.getSize(action('增加')), const Size.square(36));
    expect(tester.getSize(action('减少')), const Size.square(36));
    expect(key.currentState!.text, '2');
    await tester.tap(action('增加'));
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 3);
    expect(changes, [3]);
    expect(taps, 0);
    expect(tester.widget<IconButton>(action('增加')).disabled, isTrue);
    await tester.tap(action('增加'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(changes, [3]);
    await tester.tap(action('减少'));
    await tester.pumpAndSettle();
    expect(changes, [3, 2]);
  });

  testWidgets('表单拉伸时数字框仍靠起始端，切换 block 不丢焦点、草稿或选区', (tester) async {
    final key = GlobalKey<InputNumberState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final model = ValueNotifier<num?>(1);
    addTearDown(model.dispose);
    Widget page({bool block = false, TextDirection direction = .ltr, Style? style}) => AndroidTestHost.build(
      SizedBox(
        width: 640,
        child: FormItem(
          label: '座位数',
          labelPosition: .top,
          child: InputNumber(
            key: key,
            focusNode: focus,
            modelValue: model,
            themeData: AndroidInputThemeData(block: block),
            style: style,
          ),
        ),
      ),
      direction: direction,
    );
    await tester.pumpWidget(page());
    final full = tester.getRect(find.byType(FormItem));
    final field = tester.getRect(frame());
    expect(field.left, full.left);
    expect(field.size, const Size(144, 36));
    await tester.tapAt(.new(full.right - 10, field.center.dy));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    final editor = key.currentState!;
    focus.requestFocus();
    await tester.pump();
    editor.selectAll();
    editor.insertText('3.');
    await tester.pump();
    final selection = editor.selection;
    await tester.pumpWidget(page(block: true));
    expect(tester.getSize(frame()), const Size(640, 44));
    await tester.pumpWidget(page(block: true, style: const .new(width: 192)));
    expect(tester.getSize(frame()), const Size(192, 44));
    await tester.pumpWidget(page(direction: .rtl));
    expect(tester.getRect(frame()).right, full.right);
    expect(tester.getSize(frame()), field.size);
    expect(key.currentState, same(editor));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(editor.text, '3.');
    expect(editor.selection, selection);
  });

  testWidgets('无界行内有有限宽度，块级可覆盖密度，隐藏步进仍尊重显式宽度', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        const Row(
          mainAxisSize: .min,
          children: [
            InputNumber(),
            InputNumber(themeData: AndroidInputThemeData(block: true)),
            InputNumber(themeData: AndroidInputThemeData(controls: false), style: .new(width: 200)),
          ],
        ),
      ),
    );
    expect(tester.getSize(frame().at(0)), const Size(144, 36));
    expect(tester.getSize(frame().at(1)), const Size(144, 44));
    expect(tester.getSize(frame().at(2)), const Size(200, 36));
    await tester.pumpWidget(
      AndroidTestHost.build(
        const SizedBox(
          width: 320,
          child: InputNumber(themeData: AndroidInputThemeData(compact: true, block: true, controls: false)),
        ),
      ),
    );
    expect(tester.getSize(frame()), const Size(320, 36));
  });

  testWidgets('普通和块级数字框分别跟随对应的按钮主题高度，局部宽度不改变密度', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        const Div(
          style: .new(width: 360, vars: {Tokens.button: ButtonThemeData(minHeight: 42, blockMinHeight: 54)}),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              InputNumber(style: .new(width: '75%')),
              Button(child: '确认'),
              InputNumber(themeData: AndroidInputThemeData(block: true)),
              Button(block: true, child: '确认'),
            ],
          ),
        ),
      ),
    );
    final buttons = find.byType(Button);
    expect(tester.getSize(buttons.first).height, 42);
    expect(tester.getSize(buttons.last), const Size(360, 54));
    expect(tester.getSize(frame().first), Size(270, tester.getSize(buttons.first).height));
    expect(tester.getSize(frame().last), tester.getSize(buttons.last));
  });

  testWidgets('十进制严格步进与键盘共用基础规则，按按钮后保留主焦点和输入法', (tester) async {
    final model = ValueNotifier<num?>(.15);
    final focus = FocusNode();
    final key = GlobalKey<InputNumberState>();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        InputNumber(key: key, modelValue: model, focusNode: focus, step: .1, stepStrictly: true, precision: 2),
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
    final form = GlobalKey<FormState>();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(vars: {Tokens.input: AndroidInputThemeData(filled: true)}),
          child: Form(
            key: form,
            model: data,
            rules: {
              'amount': [RequiredFormRule(message: '请输入数值')],
            },
            child: FormItem(
              prop: 'amount',
              child: InputNumber(
                key: key,
                focusNode: focus,
                precision: 2,
                themeData: AndroidInputThemeData(filled: false),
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
    await tester.pumpWidget(AndroidTestHost.build(InputNumber(key: key, value: 2, readOnly: true), direction: .rtl));
    expect(tester.widget<IconButton>(action('增加')).disabled, isTrue);
    await tester.tap(action('减少'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 2);
    final model = ValueNotifier<num?>(2);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        InputNumber(key: key, modelValue: model, themeData: AndroidInputThemeData(controls: false), focusNode: focus),
        direction: .rtl,
      ),
    );
    expect(find.byType(IconButton), findsNothing);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(key.currentState!.value, 3);
    await tester.pumpWidget(AndroidTestHost.build(InputNumber(key: key, value: 4, disabled: true)));
    expect(tester.widget<IconButton>(action('增加')).disabled, isTrue);
    expect(key.currentState!.value, 4);
  });
}
