import 'package:flutter/widgets.dart' hide Form, FormState;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder editor() => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
  Finder action(String label) => find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label);

  testWidgets('表单实宽与非整数行高下，单行正文和光标在首帧、聚焦、编辑后都垂直居中', (tester) async {
    final key = GlobalKey<InputState>();
    final field = find.byKey(key);
    void check(String phase) {
      final middle = tester.getCenter(field).dy;
      final state = key.currentState!;
      final caret = state.rectAtOffset(0, global: true)!;
      final text = state.rectsForRange(const TextRange(start: 0, end: 1), global: true).single;
      expect(caret.center.dy, closeTo(middle, .5), reason: '$phase 光标');
      expect(text.center.dy, closeTo(middle, 1), reason: '$phase 正文');
    }

    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          MediaQuery(
            data: const MediaQueryData(size: Size(360, 844), textScaler: TextScaler.linear(1.15)),
            child: SizedBox(
              width: 304,
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  FormItem(
                    label: '昵称',
                    labelPosition: .top,
                    child: Input(key: key, value: '林小雨', placeholder: '显示名称'),
                  ),
                ],
              ),
            ),
          ),
          brightness: .dark,
          direction: direction,
        ),
      );
      expect(tester.getSize(field).height, closeTo(47.6, .01));
      check('$direction 首帧');
      await tester.tap(field);
      await tester.pump();
      check('$direction 聚焦');
      tester.testTextInput.enterText('张明');
      await tester.pump();
      check('$direction 编辑');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('清除输入法候选不提交临时文本，切到只读或禁用后关闭输入法且不再显示清除', (tester) async {
    final focus = FocusNode();
    final model = ValueNotifier('旧值');
    final key = GlobalKey<InputState>();
    final changes = <String>[];
    var clears = 0;
    addTearDown(focus.dispose);
    addTearDown(model.dispose);
    Widget page({bool readOnly = false, bool disabled = false}) => AndroidTestHost.build(
      SizedBox(
        width: 216,
        child: Input(
          key: key,
          modelValue: model,
          focusNode: focus,
          themeData: AndroidInputThemeData(clearable: true),
          readOnly: readOnly,
          disabled: disabled,
          onChanged: changes.add,
          onClear: () => clears++,
        ),
      ),
    );
    await tester.pumpWidget(page());
    await tester.tap(find.byType(Input));
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '旧值ni',
        selection: TextSelection.collapsed(offset: 4),
        composing: TextRange(start: 2, end: 4),
      ),
    );
    await tester.pump();
    expect(key.currentState!.isComposing, isTrue);
    expect(changes, isEmpty);
    await tester.tap(action('清除'));
    await tester.pumpAndSettle();
    expect(key.currentState!.isComposing, isFalse);
    expect(model.value, isEmpty);
    expect(changes, ['']);
    expect(clears, 1);
    expect(focus.hasPrimaryFocus, isTrue);
    tester.testTextInput.enterText('定稿');
    await tester.pump();
    expect(action('清除'), findsOneWidget);
    await tester.pumpWidget(page(readOnly: true));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(action('清除'), findsNothing);
    await tester.pumpWidget(page());
    focus.requestFocus();
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.pumpWidget(page(disabled: true));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(focus.hasFocus, isFalse);
    expect(action('清除'), findsNothing);
    expect(changes, ['', '定稿']);
  });

  testWidgets('窄栏内文字、图标、清除与密码并存，双倍字号仍能切换和继续输入', (tester) async {
    final key = GlobalKey<InputState>();
    final model = ValueNotifier('密码');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SizedBox(
            width: 148,
            child: Input(
              key: key,
              modelValue: model,
              obscureText: true,
              themeData: AndroidInputThemeData(
                prefix: const [Icons.lock, ' 账户'],
                suffix: Icons.info,
                clearable: true,
                showPassword: true,
              ),
              autofocus: true,
            ),
          ),
        ),
        direction: .rtl,
        brightness: .dark,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(action('清除')).width, greaterThanOrEqualTo(32));
    await tester.tap(action('显示密码'));
    await tester.pumpAndSettle();
    expect(action('隐藏密码'), findsOneWidget);
    await tester.tap(action('清除'));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('新密码');
    await tester.pump();
    expect(key.currentState!.text, '新密码');
    expect(tester.takeException(), isNull);
  });

  testWidgets('从上层入口绑定表单，外部空串同时隐藏校验文案和错误边框', (tester) async {
    final key = GlobalKey<FormState>();
    final model = <String, dynamic>{'name': ''};
    Widget page(String? external) => AndroidTestHost.build(
      SizedBox(
        width: 240,
        child: Form(
          key: key,
          model: model,
          rules: const {
            'name': [RequiredFormRule(message: '请填写姓名')],
          },
          child: FormItem(prop: 'name', error: external, child: const Input()),
        ),
      ),
    );
    const error = Color(0xffb00020);
    Color? outline() => tester.widget<Div>(editor()).style!.border!.borderTop.borderColor;
    final message = find.byWidgetPredicate((w) => w is Div && w.child == '请填写姓名');
    await tester.pumpWidget(page(null));
    final field = tester.element(find.byType(Input));
    expect(Form.of(field), same(key.currentState));
    expect(Form.maybeOf(field), same(key.currentState));
    expect(Form.of(field).validate(), isFalse);
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(outline(), error);
    await tester.pumpWidget(page(''));
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    expect(outline(), isNot(error));
    expect(key.currentState!.errorMessages['name'], '请填写姓名');
    await tester.pumpWidget(page(null));
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(outline(), error);
  });

  testWidgets('同一输入框换绑密码时不沿用上一份明文状态，普通重建不重置', (tester) async {
    final first = ValueNotifier('first');
    final second = ValueNotifier('second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final key = GlobalKey<InputState>();
    Widget page(ValueNotifier<String> model) => AndroidTestHost.build(
      SizedBox(
        width: 240,
        child: Input(
          key: key,
          modelValue: model,
          obscureText: true,
          themeData: AndroidInputThemeData(showPassword: true),
        ),
      ),
    );
    await tester.pumpWidget(page(first));
    final editor = key.currentState;
    await tester.tap(action('显示密码'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(first));
    expect(action('隐藏密码'), findsOneWidget);
    await tester.pumpWidget(page(second));
    await tester.pumpAndSettle();
    expect(action('显示密码'), findsOneWidget);
    expect(key.currentState, same(editor));
    expect(key.currentState!.text, 'second');
    expect(first.value, 'first');
  });

  testWidgets('窄屏长前后缀让位于可编辑区域，清除可点击且不交换输入焦点', (tester) async {
    const prefix = '本次付款的账户信息';
    const suffix = '还款币种人民币（元）';
    final focus = FocusNode();
    final key = GlobalKey<InputState>();
    addTearDown(focus.dispose);
    Finder slot(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 216,
            child: Input(
              key: key,
              focusNode: focus,
              themeData: AndroidInputThemeData(prefix: prefix, suffix: suffix, clearable: true),
            ),
          ),
          direction: direction,
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      final state = key.currentState!;
      state.insertText('42');
      await tester.pumpAndSettle();
      final start = tester.getRect(slot(prefix));
      final end = tester.getRect(slot(suffix));
      final gap = direction == TextDirection.ltr ? end.left - start.right : start.left - end.right;
      expect(gap, greaterThanOrEqualTo(48));
      expect(start.width, greaterThan(0));
      expect(end.width, greaterThan(0));
      await tester.tap(action('清除'));
      await tester.pumpAndSettle();
      expect(state.text, isEmpty);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('紧凑主题按字段继承，固定和自增多行按字号及内边距增高，局部可恢复默认密度', (tester) async {
    final key = GlobalKey<InputState>();
    Widget scene(Widget input, {double scale = 1}) => AndroidTestHost.build(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: .rtl,
          child: Div(
            style: const .new(vars: {Tokens.input: AndroidInputThemeData(compact: true, filled: true)}),
            child: SizedBox(width: 256, child: input),
          ),
        ),
      ),
      brightness: .dark,
    );
    await tester.pumpWidget(scene(const Input()));
    expect(tester.getSize(editor()).height, 36);
    expect(tester.widget<Div>(editor()).style!.fontSize, 14);
    await tester.pumpWidget(scene(const Input(themeData: AndroidInputThemeData(compact: false))));
    expect(tester.getSize(editor()).height, 44);
    expect(tester.widget<Div>(editor()).style!.border!.borderTop.borderWidth, 0);
    await tester.pumpWidget(scene(const Input.textarea(minLine: 3, maxLine: 3), scale: 2));
    expect(tester.getSize(editor()).height, 136);
    await tester.pumpWidget(
      scene(
        Input.textarea(
          key: key,
          minLine: 2,
          maxLine: 4,
          maxLength: 40,
          themeData: AndroidInputThemeData(showWordLimit: true, clearable: true),
        ),
      ),
    );
    final state = key.currentState!;
    expect(tester.getSize(editor()).height, 56);
    await tester.tap(find.byType(Input));
    await tester.pump();
    tester.testTextInput.enterText('a\nb\nc\nd\ne');
    await tester.pumpAndSettle();
    expect(tester.getSize(editor()).height, 96);
    final counter = find.byWidgetPredicate((w) => w is Div && w.child == '9/40');
    expect(tester.widget<Div>(counter).style!.direction, TextDirection.rtl);
    await tester.tap(action('清除'));
    await tester.pumpAndSettle();
    expect(tester.getSize(editor()).height, 56);
    expect(key.currentState, same(state));
    expect(state.text, isEmpty);
  });

  testWidgets('暗色 RTL 窄栏中的两倍字号输入与长选项保留可读的布局', (tester) async {
    Widget page(Widget child) => AndroidTestHost.build(
      MediaQuery(
        data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(2)),
        child: SizedBox(width: 200, child: child),
      ),
      direction: .rtl,
      brightness: .dark,
    );
    await tester.pumpWidget(page(const Input(value: '名称')));
    expect(tester.getSize(editor()).height, 68);
    await tester.pumpWidget(page(const Input.textarea(minLine: 3, maxLine: 3, value: '第一行\n第二行\n第三行')));
    expect(tester.getSize(editor()).height, 176);
    const label = '发送本次日程调整的通知';
    for (final option in [const Checkbox<bool>.toggle(label: label), const Radio<bool>.toggle(label: label)]) {
      await tester.pumpWidget(page(option));
      final text = find.byWidgetPredicate((w) => w is Div && w.child == label);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(text).width, lessThanOrEqualTo(160));
      expect(tester.getSize(find.byWidget(option)).height, greaterThanOrEqualTo(48));
      expect(text.hitTestable(), findsOneWidget);
    }
  });
}
