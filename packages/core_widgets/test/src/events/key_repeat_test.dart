import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout.dart';
import '../cores/div/support/el_test_app.dart';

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

  Widget keyTarget(FocusNode node, VoidCallback onPressed, {EventConfig? config, bool disabled = false}) {
    void handleKey(KeyEventDetails e) {
      if (e.logicalKey != LogicalKeyboardKey.enter) return;
      e.preventDefault();
      onPressed();
    }

    return Div(
      key: key,
      focusNode: node,
      disabled: disabled,
      event: Event(
        config: const EventConfig(keyboardActivation: .enter).merge(config),
        onTap: (_) => onPressed(),
        onKeyDown: handleKey,
        onKeyRepeat: handleKey,
      ),
      style: Style(
        width: 120,
        height: 60,
        transition: const [],
        bgColor: Color(0xFF2196F3),
        onTap: Style(bgColor: Color(0xFFF44336)),
      ),
      child: '重复触发',
    );
  }

  Future<void> focus(WidgetTester tester, FocusNode node) async {
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  }

  Color? colorOf(WidgetTester tester) =>
      tester.renderObject<RenderDiv>(find.byKey(key)).committedResolvedStyle.box.bgColor;

  testWidgets('默认首按立即触发，100ms 内重复事件被丢弃且保持消费状态，松开实时恢复', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, keyTarget(node, () => taps++));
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

  for (final interval in [Duration(milliseconds: 40), Duration(milliseconds: 200)]) {
    testWidgets('自定义重复间隔按边界生效：$interval', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(tester, keyTarget(node, () => taps++, config: EventConfig(keyRepeatInterval: interval)));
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
    await host(tester, keyTarget(node, () => taps++, config: EventConfig(keyRepeatInterval: Duration.zero)));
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
    await host(tester, keyTarget(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.byKey(key), kind: .mouse);
    expect(taps, 2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('同一节点不同物理按键分别限流，非激活键的重复回调也生效', (tester) async {
    final node = focusNode();
    final calls = <LogicalKeyboardKey>[];
    void record(KeyEventDetails event) {
      calls.add(event.logicalKey);
      event.preventDefault();
    }

    await host(
      tester,
      Div(
        focusNode: node,
        event: Event(onKeyDown: record, onKeyRepeat: record),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(Duration(milliseconds: 50));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(Duration(milliseconds: 50));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    expect(calls, [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.enter]);
    await tester.pump(Duration(milliseconds: 50));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
    expect(calls.last, LogicalKeyboardKey.arrowDown);
    expect(calls.length, 4);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
  });

  testWidgets('冒泡节点各自使用本地配置，子节点的零间隔不被祖先覆盖', (tester) async {
    final node = focusNode();
    var childCalls = 0;
    var parentCalls = 0;
    await host(
      tester,
      Div(
        event: Event(
          config: EventConfig(keyRepeatInterval: Duration(milliseconds: 200)),
          onKeyDown: (_) => parentCalls++,
          onKeyRepeat: (_) => parentCalls++,
        ),
        child: Div(
          focusNode: node,
          event: Event(
            config: EventConfig(keyRepeatInterval: Duration.zero),
            onKeyDown: (_) => childCalls++,
            onKeyRepeat: (_) => childCalls++,
          ),
        ),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    for (var index = 0; index < 2; index++) {
      await tester.pump(Duration(milliseconds: 20));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    }
    expect(childCalls, 3);
    expect(parentCalls, 1);
    await tester.pump(Duration(milliseconds: 160));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(childCalls, 4);
    expect(parentCalls, 2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('只声明 onKeyRepeat 时，从第一次实际回调开始计算间隔', (tester) async {
    final node = focusNode();
    var repeats = 0;
    await host(
      tester,
      Div(
        focusNode: node,
        event: Event(onKeyRepeat: (_) => repeats++),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(repeats, 0);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(repeats, 1);
    await tester.pump(Duration(milliseconds: 99));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(repeats, 1);
    await tester.pump(Duration(milliseconds: 1));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(repeats, 2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('跳过的重复键仍保留停止冒泡和消费结果', (tester) async {
    final node = focusNode();
    var children = 0;
    var parents = 0;
    void intercept(KeyEventDetails event) {
      children++;
      event
        ..preventDefault()
        ..stopPropagation();
    }

    await host(
      tester,
      Div(
        event: Event(onKeyDown: (_) => parents++, onKeyRepeat: (_) => parents++),
        child: Div(
          focusNode: node,
          event: Event(onKeyDown: intercept, onKeyRepeat: intercept),
        ),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
    expect(children, 1);
    expect(parents, 0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  testWidgets('同构重建不重置窗口，后续执行最新回调且按当前配置判断间隔', (tester) async {
    final node = focusNode();
    var taps = 0;
    await host(tester, keyTarget(node, () => taps++));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(Duration(milliseconds: 30));
    await host(tester, keyTarget(node, () => taps += 10));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 10));
    await host(
      tester,
      keyTarget(node, () => taps += 10, config: EventConfig(keyRepeatInterval: Duration(milliseconds: 40))),
    );
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    expect(taps, 11);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  });

  for (final reset in ['escape', 'blur', 'disabled', 'unmount']) {
    testWidgets('$reset 后清理旧窗口，不遗留重复触发限制', (tester) async {
      final node = focusNode();
      var taps = 0;
      await host(tester, keyTarget(node, () => taps++));
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump(Duration(milliseconds: 20));
      if (reset == 'escape') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else if (reset == 'blur') {
        node.unfocus();
        await tester.pump();
      } else {
        await host(tester, reset == 'disabled' ? keyTarget(node, () => taps++, disabled: true) : TestBox());
        await host(tester, keyTarget(node, () => taps++));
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
