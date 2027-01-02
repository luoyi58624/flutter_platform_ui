import 'package:android_ui/src/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder frame() =>
      find.byWidgetPredicate((w) => w is Div && w.focusNode != null && w.semantics?.properties.textField == true);
  Finder action(String label) => find.byWidgetPredicate((w) => w is IconButton && w.tooltip == label);
  Finder text(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
  Widget host(Widget input) => AndroidTestHost.build(SizedBox(width: 280, child: input));

  testWidgets('描边、填充和按钮高度主题按层合并，局部 false 能关闭祖先填充', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      host(
        Div(
          style: .new(
            vars: {
              Tokens.input: AndroidInputThemeData(filled: true),
              Tokens.button: ButtonThemeData(blockMinHeight: 52),
            },
          ),
          child: Input(focusNode: focus, themeData: AndroidInputThemeData(filled: false)),
        ),
      ),
    );
    expect(tester.getSize(frame()).height, 52);
    final style = tester.widget<Div>(frame()).style!;
    expect(style.bgColor, Color(0x00000000));
    expect(style.borderRadius, BorderRadius.circular(4));
    focus.requestFocus();
    await tester.pumpAndSettle();
    final render = tester.renderObject<RenderDiv>(frame());
    expect(render.committedResolvedStyle.box.border!.borderTop.borderWidth, 2);
    await tester.pumpWidget(host(Input(themeData: AndroidInputThemeData(filled: true))));
    expect(tester.widget<Div>(frame()).style!.bgColor!.a, closeTo(.06, .001));
  });

  for (final filled in [false, true]) {
    testWidgets('输入框聚焦加粗沿中心线过渡，文字和光标不移位：filled=$filled', (tester) async {
      final key = GlobalKey<InputState>();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        host(
          Input(
            key: key,
            focusNode: focus,
            value: 'draft',
            themeData: AndroidInputThemeData(filled: filled),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final render = tester.renderObject<RenderDiv>(frame());
      final state = key.currentState!;
      final origin = tester.getRect(frame());
      final caret = state.rectAtOffset(2, global: true);
      final text = state.rectsForRange(const .new(start: 0, end: 2), global: true);
      expect(caret, isNotNull);
      expect(text, isNotEmpty);
      void check(Matcher width) {
        final border = render.committedResolvedStyle.box.border!;
        expect(border.align, BorderAlign.center);
        expect(border.borderBottom.borderWidth, width);
        expect(border.isUniform, !filled);
        expect(tester.getRect(frame()), origin);
        expect(state.rectAtOffset(2, global: true), caret);
        expect(state.rectsForRange(const .new(start: 0, end: 2), global: true), text);
      }

      check(equals(1));
      focus.requestFocus();
      await tester.pump();
      await tester.pump();
      await tester.pump(const .new(milliseconds: 75));
      check(inExclusiveRange(1, 2));
      await tester.pumpAndSettle();
      check(equals(2));
      focus.unfocus();
      await tester.pumpAndSettle();
      check(equals(1));
    });
  }

  testWidgets('组字、普通重建与外部值同步不换编辑状态；清除后可撤销且保留焦点和输入法', (tester) async {
    final model = ValueNotifier('');
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    final key = GlobalKey<InputState>();
    final changes = <String>[];
    Widget page(bool error) => host(
      Input(
        key: key,
        modelValue: model,
        onChanged: changes.add,
        focusNode: focus,
        themeData: AndroidInputThemeData(clearable: true, error: error),
      ),
    );
    await tester.pumpWidget(page(false));
    focus.requestFocus();
    await tester.pump();
    final state = key.currentState!;
    state.debugBuffer.applyInput(0, 0, '你', composing: TextRange(start: 0, end: 1));
    await tester.pump();
    expect(model.value, '');
    expect(changes, isEmpty);
    expect(action('清除'), findsOneWidget);
    await tester.pumpWidget(page(true));
    expect(key.currentState, same(state));
    expect(state.isComposing, isTrue);
    expect(state.text, '你');
    state.debugBuffer.finishImeComposition();
    await tester.pumpAndSettle();
    expect(changes, ['你']);
    await tester.tap(action('清除'));
    await tester.pumpAndSettle();
    expect(model.value, '');
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(state.undo(), isTrue);
    await tester.pumpAndSettle();
    expect(model.value, '你');
    model.value = '你好';
    await tester.pumpAndSettle();
    expect(state.text, '你好');
  });

  testWidgets('Tab 到清除后 Enter 激活附属按钮，不提交正文，清空后立即继续输入', (tester) async {
    final focus = FocusNode();
    final key = GlobalKey<InputState>();
    final submitted = <String>[];
    final changes = <String>[];
    final keyDowns = <LogicalKeyboardKey>[];
    addTearDown(focus.dispose);
    final model = ValueNotifier('项目');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      host(
        Input(
          key: key,
          focusNode: focus,
          modelValue: model,
          themeData: AndroidInputThemeData(clearable: true),
          onChanged: changes.add,
          onSubmitted: submitted.add,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) keyDowns.add(event.logicalKey);
            return KeyEventResult.ignored;
          },
        ),
      ),
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(focus.hasPrimaryFocus, isFalse);
    keyDowns.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(key.currentState!.text, '项目');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(submitted, isEmpty);
    expect(keyDowns, isEmpty);
    expect(changes, ['']);
    expect(action('清除'), findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('继续');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(submitted, ['继续']);
    expect(changes, ['', '继续']);
    expect(keyDowns, [LogicalKeyboardKey.enter]);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('同值重置表单后，上一份密码的显示状态不能带到新文档', (t) async {
    final form = GlobalKey<FormState>();
    await t.pumpWidget(
      host(
        Form(
          key: form,
          model: {'password': 'fish'},
          child: const FormItem(
            prop: 'password',
            child: Input(autofocus: true, obscureText: true, themeData: AndroidInputThemeData(showPassword: true)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(action('显示密码'));
    await t.pumpAndSettle();
    expect(action('隐藏密码'), findsOneWidget);
    form.currentState!.reset();
    await t.pumpAndSettle();
    expect(action('显示密码'), findsOneWidget);
    expect(t.testTextInput.setClientArgs!['obscureText'], isTrue);
  });

  testWidgets('密码显示切换保留正文、选区和模型，按钮操作不冒泡为正文点击', (tester) async {
    final model = ValueNotifier('12345678');
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    final key = GlobalKey<InputState>();
    var taps = 0;
    await tester.pumpWidget(
      host(
        Input(
          key: key,
          modelValue: model,
          focusNode: focus,
          obscureText: true,
          themeData: AndroidInputThemeData(showPassword: true),
          onPressed: (_) => taps++,
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    key.currentState!.setSelection(TextSelection(baseOffset: 2, extentOffset: 5));
    await tester.pump();
    expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
    await tester.tap(action('显示密码'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.setClientArgs!['obscureText'], isFalse);
    expect(key.currentState!.selection, TextSelection(baseOffset: 2, extentOffset: 5));
    expect(model.value, '12345678');
    expect(focus.hasPrimaryFocus, isTrue);
    expect(taps, 0);
    await tester.tap(action('隐藏密码'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
    expect(taps, 0);
  });

  testWidgets('前后缀与过滤规则支持 RTL，字数统计显示已确认内容且不替换编辑根', (tester) async {
    final key = GlobalKey<InputState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 280,
          child: Input(
            key: key,
            themeData: AndroidInputThemeData(prefix: '¥', suffix: '元', showWordLimit: true),
            maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        direction: .rtl,
      ),
    );
    final state = key.currentState!;
    state.insertText('12a34');
    await tester.pumpAndSettle();
    expect(state.text, '1234');
    expect(text('4/8'), findsOneWidget);
    expect(tester.getCenter(text('¥')).dx, greaterThan(tester.getCenter(text('元')).dx));
    expect(tester.getSize(frame()).height, 44);
    expect(key.currentState, same(state));
  });

  testWidgets('多行按行数排版，表单错误只有外部提示，禁用只读不显示清除动作', (tester) async {
    final form = GlobalKey<FormState>();
    final key = GlobalKey<InputState>();
    final data = <String, dynamic>{'notes': ''};
    await tester.pumpWidget(
      host(
        Form(
          key: form,
          model: data,
          rules: {
            'notes': [RequiredFormRule(message: '请填写备注')],
          },
          child: FormItem(
            prop: 'notes',
            child: Input.textarea(key: key, minLine: 3, maxLine: 3, placeholder: '备注'),
          ),
        ),
      ),
    );
    expect(tester.getSize(frame()).height, 104);
    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(text('请填写备注'), findsOneWidget);
    key.currentState!.insertText('第一行\n第二行');
    await tester.pumpAndSettle();
    expect(data['notes'], '第一行\n第二行');
    form.currentState!.reset();
    await tester.pumpAndSettle();
    expect(key.currentState!.text, '');
    await tester.pumpWidget(
      host(Input(value: '只读', readOnly: true, themeData: AndroidInputThemeData(clearable: true))),
    );
    expect(action('清除'), findsNothing);
    await tester.pumpWidget(
      host(Input(value: '禁用', disabled: true, themeData: AndroidInputThemeData(clearable: true))),
    );
    expect(action('清除'), findsNothing);
    expect(tester.widget<Div>(frame()).disabled, isTrue);
    expect(tester.takeException(), isNull);
  });
}
