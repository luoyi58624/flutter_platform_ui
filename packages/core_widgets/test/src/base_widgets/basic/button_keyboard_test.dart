import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';
import '../../../support/layout.dart';

void main() {
  final key = ValueKey('button-keyboard');

  FocusNode focusNode() {
    final node = FocusNode();
    addTearDown(node.dispose);
    return node;
  }

  Future<void> host(WidgetTester tester, Widget child) => tester.pumpWidget(
    App(
      child: ElTestApp(
        home: ElTestScaffold(body: TestFrame(child: child)),
      ),
    ),
  );

  Widget button(FocusNode node, VoidCallback tap, {Event? event, bool disabled = false}) => Button(
    key: key,
    focusNode: node,
    onTap: (_) => tap(),
    disabled: disabled,
    event: event,
    style: Style(
      width: 120,
      height: 60,
      transition: const [],
      bgColor: Color(0xFF2196F3),
      onTap: Style(bgColor: Color(0xFFF44336)),
    ),
    child: '确认',
  );

  Future<void> focus(WidgetTester tester, FocusNode node) async {
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  }

  final surface = find.descendant(of: find.byKey(key), matching: find.byType(Div)).first;
  Color? colorOf(WidgetTester tester) => tester.renderObject<RenderDiv>(surface).committedResolvedStyle.box.bgColor;

  testWidgets('Enter 首按立即点击，长按期间持续消费重复键但不连点，松开恢复样式', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, button(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
    await tester.pump();
    expect(colorOf(tester), Color(0xFFF44336));
    expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 500));
    expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
    expect(taps, 1);
    expect(colorOf(tester), Color(0xFFF44336));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
    expect(colorOf(tester), Color(0xFF2196F3));
  });

  testWidgets('小键盘回车按下激活，空格重复不触发、松开激活一次、Esc 可取消', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, button(node, () => taps++));
    await focus(tester, node);

    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.numpadEnter), isTrue);
    expect(taps, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.numpadEnter);
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.space), isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space), isTrue);
    expect(taps, 1);
    expect(await tester.sendKeyUpEvent(LogicalKeyboardKey.space), isTrue);
    expect(taps, 2);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.escape), isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
  });

  testWidgets('单独订阅 onKeyRepeat 不会接管默认键盘激活，也不影响指针点击', (tester) async {
    final node = focusNode();
    var taps = 0;
    var repeats = 0;
    await host(tester, button(node, () => taps++, event: Event(onKeyRepeat: (_) => repeats++)));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect((repeats, taps), (1, 2));
    await tester.tap(surface);
    expect(taps, 3);
  });

  for (final (mode, enter, space) in [
    (KeyboardActivation.none, false, false),
    (KeyboardActivation.enter, true, false),
    (KeyboardActivation.space, false, true),
    (KeyboardActivation.button, true, true),
  ]) {
    testWidgets('按钮可显式覆盖激活策略：$mode，不影响指针点击', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(
        tester,
        button(
          node,
          () => taps++,
          event: Event(config: EventConfig(keyboardActivation: mode)),
        ),
      );
      await focus(tester, node);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      expect(taps, enter ? 2 : 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(taps, (enter ? 2 : 0) + (space ? 1 : 0));
      await tester.tap(surface);
      expect(taps, (enter ? 2 : 0) + (space ? 1 : 0) + 1);
    });
  }

  testWidgets('零间隔只影响显式订阅的重复回调，不会重复触发默认点击', (tester) async {
    final node = focusNode();
    var taps = 0;
    var repeats = 0;
    await host(
      tester,
      button(
        node,
        () => taps++,
        event: Event(
          config: const EventConfig(keyRepeatInterval: Duration.zero),
          onKeyRepeat: (_) => repeats++,
        ),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    for (var index = 0; index < 4; index++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    }
    expect((taps, repeats), (1, 4));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('默认窗口不会限制鼠标点击或下一次实际按下', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, button(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.byKey(key), kind: .mouse);
    expect(taps, 2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('按住空格时替换点击回调并增加按键监听，松开时只执行最新回调', (tester) async {
    final node = focusNode();
    var taps = 0;
    var ups = 0;
    await host(tester, button(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await host(tester, button(node, () => taps += 10, event: Event(onKeyUp: (_) => ups++)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect((taps, ups), (10, 1));
  });

  for (final reset in ['escape', 'blur', 'disabled', 'unmount', 'policy']) {
    testWidgets('$reset 后取消空格，重新聚焦后重复键和旧抬起均不会点击', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(tester, button(node, () => taps++));
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      if (reset == 'escape') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else if (reset == 'blur') {
        node.unfocus();
        await tester.pump();
      } else if (reset == 'policy') {
        await host(
          tester,
          button(
            node,
            () => taps++,
            event: const Event(config: EventConfig(keyboardActivation: .enter)),
          ),
        );
        await host(tester, button(node, () => taps++));
      } else {
        await host(tester, reset == 'disabled' ? button(node, () => taps++, disabled: true) : TestBox());
        await host(tester, button(node, () => taps++));
      }
      await focus(tester, node);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(taps, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(taps, 1);
    });
  }
}
