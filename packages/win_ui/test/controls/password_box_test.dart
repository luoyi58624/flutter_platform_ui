import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  late FocusNode focus;
  late InputState field;
  late double masked;
  late WidgetTester tester;

  final eye = find.byWidgetPredicate((w) => w is WinIcon && w.symbol == .eye);
  Widget frame({String text = 'fish', bool allowReveal = true, bool disabled = false}) => WinStage.build(
    Input(
      obscureText: true,
      value: text,
      disabled: disabled,
      themeData: WinInputThemeData(allowReveal: allowReveal),
      focusNode: focus,
      autofocus: true,
      obscuringCharacter: '\u200b',
    ),
  );

  Future<void> mount(WidgetTester t) async {
    tester = t;
    focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(frame());
    await t.pumpAndSettle();
    field = t.state<InputState>(find.byType(Input));
    masked = field.rectAtOffset(4)!.left;
  }

  void check(bool visible) {
    expect(field.rectAtOffset(4)!.left, visible ? greaterThan(masked) : equals(masked));
    expect(find.semantics.byValue('fish'), findsNothing);
    expect(find.semantics.byValue('\u200b' * 4), findsOne);
    if (tester.testTextInput.hasAnyClients) {
      expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
    }
  }

  testWidgets('同值重置表单后，未松开的查看按钮不再显示新文档', (t) async {
    tester = t;
    final form = GlobalKey<FormState>();
    await t.pumpWidget(
      WinStage.build(
        Form(
          key: form,
          model: {'password': 'fish'},
          child: const FormItem(
            prop: 'password',
            child: Input(
              autofocus: true,
              obscureText: true,
              obscuringCharacter: '\u200b',
              themeData: WinInputThemeData(allowReveal: true),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    field = t.state<InputState>(find.byType(Input));
    masked = field.rectAtOffset(4)!.left;
    final pointer = await t.startGesture(t.getCenter(eye));
    await t.pumpAndSettle();
    check(true);
    form.currentState!.reset();
    await t.pumpAndSettle();
    check(false);
    await pointer.up();
  });

  testWidgets('按住眼睛才显示，保留选区和输入连接；松开、取消或移出立即藏起', (t) async {
    await mount(t);
    field.selectAll();
    final selection = field.selection;
    await t.pump();
    check(false);
    final pointer = await t.createGesture(kind: .mouse);
    final point = t.getCenter(eye);
    await pointer.addPointer(location: point);
    addTearDown(pointer.removePointer);
    await pointer.down(point);
    await t.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    check(true);
    await pointer.up();
    await t.pumpAndSettle();
    check(false);
    await pointer.down(point);
    await t.pumpAndSettle();
    check(true);
    await pointer.cancel();
    await t.pumpAndSettle();
    check(false);
    await pointer.down(point);
    await t.pumpAndSettle();
    check(true);
    await pointer.moveTo(.zero);
    await t.pumpAndSettle();
    check(false);
    await pointer.up();
    expect(field.selection, selection);
  });

  testWidgets('按住 Alt+F8 临时查看；先松开 Alt、失焦、窗口失活和更换内容都恢复掩码', (t) async {
    await mount(t);
    Future<void> begin() async {
      focus.requestFocus();
      await t.pump();
      await t.sendKeyDownEvent(.altLeft);
      await t.sendKeyDownEvent(.f8);
      await t.pumpAndSettle();
      check(true);
    }

    Future<void> end() async {
      await t.sendKeyUpEvent(.altLeft);
      await t.pumpAndSettle();
      check(false);
      await t.sendKeyUpEvent(.f8);
    }

    await begin();
    await end();
    await begin();
    focus.unfocus();
    await t.pumpAndSettle();
    check(false);
    await end();
    await begin();
    t.binding.handleAppLifecycleStateChanged(.inactive);
    await t.pumpAndSettle();
    check(false);
    t.binding.handleAppLifecycleStateChanged(.resumed);
    await end();
    await begin();
    await t.pumpWidget(frame(text: 'next'));
    await t.pumpAndSettle();
    check(false);
    await end();
  });

  testWidgets('普通密码默认不能查看；按住时外部修改模型立即遮蔽新文本', (t) async {
    tester = t;
    final model = ValueNotifier('fish');
    addTearDown(model.dispose);
    Widget page({WinInputThemeData? theme}) => WinStage.build(
      Input(modelValue: model, obscureText: true, obscuringCharacter: '\u200b', autofocus: true, themeData: theme),
    );
    await t.pumpWidget(page());
    await t.pumpAndSettle();
    field = t.state<InputState>(find.byType(Input));
    masked = field.rectAtOffset(4)!.left;
    expect(eye, findsNothing);
    check(false);
    await t.pumpWidget(page(theme: const .new(allowReveal: true)));
    final press = await t.startGesture(t.getCenter(eye));
    await t.pumpAndSettle();
    check(true);
    model.value = 'next';
    await t.pumpAndSettle();
    expect(field.text, 'next');
    expect(find.semantics.byValue('next'), findsNothing);
    check(false);
    await press.up();
  });

  testWidgets('查看权限关闭及禁用时没有眼睛，快捷键不能绕过', (t) async {
    await mount(t);
    await t.pumpWidget(frame(allowReveal: false));
    expect(eye, findsNothing);
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(.f8);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
    check(false);
    await t.pumpWidget(frame(disabled: true));
    await t.pumpAndSettle();
    expect(eye, findsNothing);
    check(false);
  });
}
