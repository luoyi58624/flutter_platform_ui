import 'package:base_ui/base_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import '../div/support/el_test_app.dart';

void main() {
  final key = ValueKey('key-repeat');

  FocusNode focusNode() {
    final node = FocusNode();
    addTearDown(node.dispose);
    return node;
  }

  Future<void> host(WidgetTester tester, Widget child) => tester.pumpWidget(
    ElTestApp(
      home: ElTestScaffold(body: TestFrame(child: child)),
    ),
  );

  Widget button(FocusNode node, VoidCallback onPressed, {ElEvent? event, bool disabled = false}) => ElButton(
    key: key,
    focusNode: node,
    onPressed: onPressed,
    disabled: disabled,
    event: event,
    style: ElButtonStyle(
      style: ElStyle(
        width: 120,
        height: 60,
        transition: const [],
        bgColor: Color(0xFF2196F3),
        onTap: ElStyle(bgColor: Color(0xFFF44336)),
      ),
    ),
    child: '重复触发',
  );

  Future<void> focus(WidgetTester tester, FocusNode node) async {
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  }

  final surface = find.descendant(
    of: find.byKey(key),
    matching: find.byWidgetPredicate((widget) => widget is ElView && widget.semantics?.properties.button == true),
  );
  Color? colorOf(WidgetTester tester) => tester.renderObject<ElRenderView>(surface).committedResolvedStyle.box.bgColor;

  testWidgets('默认首按立即触发，100ms 内重复事件被丢弃且保持消费状态，松开实时恢复', (tester) async {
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
    await tester.pump(Duration(milliseconds: 99));
    expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 1));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
    await tester.pump(Duration(milliseconds: 500));
    expect(taps, 2, reason: '跳过的事件不排队，也不会自行补发');
    expect(colorOf(tester), Color(0xFFF44336));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 2);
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

  testWidgets('只接管重复键也会停用整组默认键盘激活，指针仍可点击', (tester) async {
    final node = focusNode();
    var taps = 0;
    var repeats = 0;
    await host(tester, button(node, () => taps++, event: ElEvent(onKeyRepeat: (_) => repeats++)));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect((repeats, taps), (1, 0));
    await tester.tap(surface);
    expect(taps, 1);
  });

  for (final interval in [Duration(milliseconds: 40), Duration(milliseconds: 200)]) {
    testWidgets('自定义重复间隔按边界生效：$interval', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(
        tester,
        button(
          node,
          () => taps++,
          event: ElEvent(config: ElEventConfig(keyRepeatInterval: interval)),
        ),
      );
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump(interval - Duration(milliseconds: 1));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      expect(taps, 1);
      await tester.pump(Duration(milliseconds: 1));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      expect(taps, 2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    });
  }

  testWidgets('零间隔不限制连续重复，普通点击与新的按下也不等待', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(
      tester,
      button(
        node,
        () => taps++,
        event: ElEvent(config: ElEventConfig(keyRepeatInterval: Duration.zero)),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    for (var index = 0; index < 4; index++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    }
    expect(taps, 5);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 6);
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

  testWidgets('同构重建不重置窗口，后续执行最新回调且按当前配置判断间隔', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, button(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(Duration(milliseconds: 30));
    await host(tester, button(node, () => taps += 10));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 10));
    await host(
      tester,
      button(
        node,
        () => taps += 10,
        event: ElEvent(config: ElEventConfig(keyRepeatInterval: Duration(milliseconds: 40))),
      ),
    );
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 11);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  for (final reset in ['escape', 'blur', 'disabled', 'unmount']) {
    testWidgets('$reset 后清理旧窗口，不遗留重复触发限制', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(tester, button(node, () => taps++));
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump(Duration(milliseconds: 20));
      if (reset == 'escape') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else if (reset == 'blur') {
        node.unfocus();
        await tester.pump();
      } else {
        await host(tester, reset == 'disabled' ? button(node, () => taps++, disabled: true) : TestBox());
        await host(tester, button(node, () => taps++));
      }
      await focus(tester, node);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      expect(taps, 2);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      expect(taps, 2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    });
  }
}
