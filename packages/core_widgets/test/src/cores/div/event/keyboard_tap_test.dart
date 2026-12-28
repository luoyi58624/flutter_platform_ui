import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/element/element.dart' show DivElementTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/el_test_app.dart';

void main() {
  final key = ValueKey('keyboard-tap');
  final base = Color(0xFF2196F3);
  final pressed = Color(0xFFF44336);
  const activation = EventConfig(keyboardActivation: .button);
  const feedback = Event(config: activation);

  Style style() => Style(
    width: 120,
    height: 64,
    bgColor: base,
    onTap: Style(bgColor: pressed),
  );

  Color? colorOf(WidgetTester tester, [Key? target]) =>
      tester.renderObject<RenderDiv>(find.byKey(target ?? key)).committedResolvedStyle.box.bgColor;

  Future<void> host(WidgetTester tester, Widget child) => tester.pumpWidget(
    ElTestApp(
      home: ElTestScaffold(body: TestFrame(child: child)),
    ),
  );

  Future<void> focus(WidgetTester tester, FocusNode node) async {
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
  }

  for (final activationKey in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter, LogicalKeyboardKey.space]) {
    testWidgets('普通 Div 即使有 onTap 也不模拟键盘按压：${activationKey.keyLabel}', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var builds = 0;
      final calls = <String>[];
      await host(
        tester,
        Div(
          key: key,
          focusNode: node,
          style: style(),
          event: Event(
            onTapDown: (_) => calls.add('down'),
            onTap: (_) => calls.add('tap'),
            onTapUp: (_) => calls.add('up'),
          ),
          child: Builder(
            builder: (_) {
              builds++;
              return Text('按压');
            },
          ),
        ),
      );
      await focus(tester, node);
      expect(colorOf(tester), base);
      await tester.sendKeyDownEvent(activationKey);
      await tester.pump();
      expect(colorOf(tester), base);
      await tester.sendKeyRepeatEvent(activationKey);
      await tester.pump();
      expect(colorOf(tester), base);
      await tester.sendKeyUpEvent(activationKey);
      await tester.pump();
      expect(colorOf(tester), base);
      expect(calls, isEmpty);
      expect(builds, 1);
    });
  }

  testWidgets('显式启用键盘反馈时，焦点变体创建的内部焦点节点也能驱动按压样式', (tester) async {
    await host(
      tester,
      Div(
        key: key,
        event: feedback,
        style: style().merge(Style(onFocusVisible: Style(opacity: 0.8))),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(find.byKey(key)).committedResolvedStyle.box.opacity, 0.8);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), base);
  });

  for (final enter in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter]) {
    testWidgets('主焦点的 ${enter.keyLabel} 首按触发一次点击，普通按键不被消费', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var taps = 0;
      final phases = <String>[];
      await host(
        tester,
        Div(
          key: key,
          focusNode: node,
          style: style(),
          event: Event(
            config: const EventConfig(keyboardActivation: .enter),
            onTap: (e) {
              expect(e.hasPrimaryFocus, isTrue);
              expect(e.originalEvent, isA<KeyDownEvent>());
              expect(e.keyEvent?.logicalKey, enter);
              expect(e.tapCount, 1);
              taps++;
            },
            onKeyDown: (_) => phases.add('keyDown'),
          ),
        ),
      );
      await focus(tester, node);
      expect(await tester.sendKeyDownEvent(enter), isTrue);
      expect(taps, 1);
      await tester.pump();
      expect(colorOf(tester), pressed);
      await tester.sendKeyUpEvent(enter);
      await tester.pump();
      expect(colorOf(tester), base);
      expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA), isFalse);
      await tester.pump();
      expect(colorOf(tester), base);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      expect(taps, 1);
      expect(phases, ['keyDown', 'keyDown']);
    });
  }

  testWidgets('默认激活策略按键时读取，实例可用 none 明确关闭', (tester) async {
    final previous = Event.defaultConfig;
    addTearDown(() => Event.defaultConfig = previous);
    final node = FocusNode();
    addTearDown(node.dispose);
    final taps = <LogicalKeyboardKey>[];
    Widget buildDiv([EventConfig? config]) => Div(
      focusNode: node,
      event: Event(config: config, onTap: (e) => taps.add(e.keyEvent!.logicalKey)),
    );
    await host(tester, buildDiv());
    await focus(tester, node);
    Event.defaultConfig = const EventConfig(keyboardActivation: .space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await host(tester, buildDiv(const EventConfig(keyboardActivation: .none)));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, [LogicalKeyboardKey.space]);
  });

  testWidgets('按键冒泡时祖先可以阻止 Enter 的默认点击', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var taps = 0;
    await host(
      tester,
      Div(
        event: Event(onKeyDown: (e) => e.preventDefault()),
        child: Div(
          focusNode: node,
          style: style(),
          event: Event(config: activation, onTap: (_) => taps++),
        ),
      ),
    );
    await focus(tester, node);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
    expect(taps, 0);
  });

  testWidgets('只声明空格激活和点击即可参与 Tab 遍历，松开后的点击沿按压路径冒泡', (tester) async {
    final calls = <String>[];
    await host(
      tester,
      Div(
        event: Event(
          onKeyDown: (_) => calls.add('keyDown'),
          onKeyUp: (_) => calls.add('keyUp'),
          onTap: (e) {
            expect(e.hasPrimaryFocus, isFalse);
            expect(e.keyEvent, isA<KeyUpEvent>());
            calls.add('outerTap');
          },
        ),
        child: Div(
          key: key,
          style: style(),
          event: Event(
            config: const EventConfig(keyboardActivation: .space),
            onTapDown: (_) => calls.add('down'),
            onTapUp: (_) => calls.add('up'),
            onTap: (e) {
              expect(e.hasPrimaryFocus, isTrue);
              expect(e.keyEvent, isA<KeyUpEvent>());
              expect(e.keyEvent?.logicalKey, LogicalKeyboardKey.space);
              expect(e.tapCount, 1);
              calls.add('tap');
            },
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    calls.clear();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(colorOf(tester), pressed);
    expect(calls, ['down', 'keyDown']);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(calls, ['down', 'keyDown', 'up', 'keyUp', 'tap', 'outerTap']);
  });

  for (final phase in ['down', 'up']) {
    testWidgets('祖先在空格 $phase 阶段 preventDefault 会取消点击，但不影响按压收尾和下一次激活', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var prevent = true;
      final calls = <String>[];
      await host(
        tester,
        Div(
          event: Event(
            onKeyDown: (e) {
              if (prevent && phase == 'down') e.preventDefault();
            },
            onKeyUp: (e) {
              if (prevent && phase == 'up') e.preventDefault();
            },
          ),
          child: Div(
            focusNode: node,
            event: Event(
              config: activation,
              onTapDown: (_) => calls.add('down'),
              onTapUp: (_) => calls.add('up'),
              onTap: (_) => calls.add('tap'),
            ),
          ),
        ),
      );
      await focus(tester, node);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(calls, ['down', 'up']);
      prevent = false;
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(calls, ['down', 'up', 'down', 'up', 'tap']);
    });
  }

  testWidgets('主焦点没有点击回调时，Enter 不会激活外层点击区域', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var taps = 0;
    await host(
      tester,
      Div(
        event: Event(onTap: (_) => taps++),
        child: Div(focusNode: node, style: style(), event: feedback),
      ),
    );
    await focus(tester, node);
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.enter), isFalse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(taps, 0);
  });

  testWidgets('按住时重建并替换事件闭包，释放仍退出按压态', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget buildDiv(String label) => Div(
      key: key,
      focusNode: node,
      style: style(),
      event: Event(config: activation, onKeyDown: (_) {}),
      child: label,
    );
    await host(tester, buildDiv('之前'));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    await host(tester, buildDiv('之后'));
    expect(colorOf(tester), pressed);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), base);
  });

  testWidgets('多个激活键同时按住，全部释放后才恢复；Esc 取消本轮反馈', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await host(tester, Div(key: key, focusNode: node, style: style(), event: feedback));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(colorOf(tester), base);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(colorOf(tester), base);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
  });

  testWidgets('失焦立即清除，重新聚焦后旧按键释放不会恢复按压态', (tester) async {
    final node = FocusNode();
    final other = FocusNode();
    addTearDown(node.dispose);
    addTearDown(other.dispose);
    await host(
      tester,
      Row(
        children: [
          Div(key: key, focusNode: node, style: style(), event: feedback),
          Div(focusNode: other),
        ],
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    await focus(tester, other);
    expect(colorOf(tester), base);
    await focus(tester, node);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), base);
  });

  testWidgets('按住时禁用或卸载会清除反馈，不向下一次挂载泄漏', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget buildDiv(bool disabled) =>
        Div(key: key, focusNode: node, style: style(), event: feedback, disabled: disabled);
    await host(tester, buildDiv(false));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    await host(tester, buildDiv(true));
    expect(colorOf(tester), base);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await host(tester, buildDiv(false));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await host(tester, TestBox());
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await host(tester, buildDiv(false));
    expect(colorOf(tester), base);
    expect(tester.takeException(), isNull);
  });

  for (final releaseKeyboardFirst in [true, false]) {
    testWidgets('指针与键盘共用按压态，单方释放不清除另一方：$releaseKeyboardFirst', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await host(tester, Div(key: key, focusNode: node, style: style(), event: feedback));
      await focus(tester, node);
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)), kind: .mouse);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(colorOf(tester), pressed);
      if (releaseKeyboardFirst) {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      } else {
        await gesture.up();
      }
      await tester.pump();
      expect(colorOf(tester), pressed);
      if (releaseKeyboardFirst) {
        await gesture.up();
      } else {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      }
      await tester.pump();
      expect(colorOf(tester), base);
    });
  }

  testWidgets('键盘事件冒泡时，只给拥有主焦点的 Div 应用按压态', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final parentKey = ValueKey('keyboard-tap-parent');
    await host(
      tester,
      Div(
        key: parentKey,
        style: style(),
        child: Div(key: key, focusNode: node, style: style(), event: feedback),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), pressed);
    expect(colorOf(tester, parentKey), base);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(colorOf(tester), base);
  });

  testWidgets('Enter 点击沿按压路径冒泡，重复键不重复派发点击', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final phases = <String>[];
    final parents = <String>[];
    void record(String label, EventDetails event) {
      phases.add(label);
      expect(event.originalEvent, isA<KeyEvent>());
      expect((event.originalEvent! as KeyEvent).logicalKey, LogicalKeyboardKey.enter);
    }

    await host(
      tester,
      Div(
        event: Event(
          onTapDown: (_) => parents.add('tapDown'),
          onTap: (_) => parents.add('tap'),
          onTapUp: (_) => parents.add('tapUp'),
        ),
        child: Div(
          key: key,
          focusNode: node,
          style: style(),
          event: Event(
            config: activation,
            onTapDown: (e) => record('tapDown', e),
            onTapUp: (e) => record('tapUp', e),
            onKeyDown: (e) => record('keyDown', e),
            onKeyRepeat: (e) => record('keyRepeat', e),
            onKeyUp: (e) => record('keyUp', e),
            onTap: (e) => record('tap', e),
          ),
        ),
      ),
    );
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(Duration(milliseconds: 100));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(phases, ['tapDown', 'keyDown', 'tap', 'keyRepeat', 'tapUp', 'keyUp']);
    expect(parents, ['tapDown', 'tap', 'tapUp']);
  });

  for (final (stopDown, cancel) in [(true, false), (true, true), (false, false), (false, true)]) {
    final stage = stopDown ? 'TapDown' : 'TapUp';
    testWidgets('键盘 $stage 在中层截断，外层仍配对收尾且原始按键独立冒泡，取消=$cancel', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final calls = <String>[];
      final keys = <String>[];
      await host(
        tester,
        Div(
          event: Event(
            onTapDown: (_) => calls.add('outer:tapDown'),
            onTap: (_) => calls.add('outer:tap'),
            onTapUp: (_) => calls.add('outer:tapUp'),
            onTapCancel: (_) => calls.add('outer:tapCancel'),
            onKeyDown: (_) => keys.add('keyDown'),
            onKeyRepeat: (_) => keys.add('keyRepeat'),
            onKeyUp: (_) => keys.add('keyUp'),
          ),
          child: Div(
            event: Event(
              onTapDown: (event) {
                calls.add('middle:tapDown');
                if (stopDown) event.stopPropagation();
              },
              onTapUp: (event) {
                calls.add('middle:tapUp');
                if (!stopDown) event.stopPropagation();
              },
              onTapCancel: (_) => calls.add('middle:tapCancel'),
            ),
            child: Div(
              focusNode: node,
              event: Event(
                config: activation,
                onTapDown: (_) => calls.add('inner:tapDown'),
                onTap: (_) => calls.add('inner:tap'),
                onTapUp: (_) => calls.add('inner:tapUp'),
                onTapCancel: (_) => calls.add('inner:tapCancel'),
              ),
            ),
          ),
        ),
      );
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(Duration(milliseconds: 101));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      if (cancel) await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      final end = cancel ? 'tapCancel' : 'tapUp';
      expect(calls, [
        'inner:tapDown',
        'middle:tapDown',
        if (!stopDown) 'outer:tapDown',
        'inner:$end',
        'middle:$end',
        if (!stopDown) 'outer:tapCancel',
        if (!cancel) 'inner:tap',
      ]);
      expect(keys, [
        'keyDown',
        'keyRepeat',
        if (cancel) ...['keyDown', 'keyUp'],
        'keyUp',
      ]);
    });
  }

  testWidgets('键盘 TapDown 内同步禁用时，取消只交给已经收到按下的节点', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    late DivElement element;
    final calls = <String>[];
    await host(
      tester,
      Div(
        event: Event(onTapDown: (_) => calls.add('parentDown'), onTapCancel: (_) => calls.add('parentCancel')),
        child: Div(
          key: key,
          focusNode: node,
          event: Event(
            config: activation,
            onTapDown: (_) {
              calls.add('down');
              element.setDisabledForTest(true);
            },
            onTapCancel: (_) => calls.add('cancel'),
          ),
        ),
      ),
    );
    element = tester.element<DivElement>(find.byKey(key));
    await focus(tester, node);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, ['down', 'cancel']);
  });

  for (final cancel in ['escape', 'blur', 'disabled', 'unmount']) {
    testWidgets('键盘按压在 $cancel 时只取消一次，旧按键释放不再发送 TapUp', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final phases = <String>[];
      final cancellations = <PointerEvent?>[];
      Widget buildDiv(bool disabled) => Div(
        key: key,
        focusNode: node,
        style: style(),
        disabled: disabled,
        event: Event(
          config: activation,
          onTap: (_) => phases.add('tap'),
          onTapDown: (_) => phases.add('tapDown'),
          onTapUp: (_) => phases.add('tapUp'),
          onTapCancel: (event) {
            phases.add('tapCancel');
            cancellations.add(event);
          },
        ),
      );
      await host(tester, buildDiv(false));
      await focus(tester, node);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      if (cancel == 'escape') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else if (cancel == 'blur') {
        node.unfocus();
        await tester.pump();
      } else {
        await host(tester, cancel == 'disabled' ? buildDiv(true) : TestBox());
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(phases, ['tapDown', 'tapCancel']);
      expect(cancellations.single, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final enter in [LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter]) {
    testWidgets('${enter.keyLabel} 点击内立即转移焦点，按压链仅取消一次且不再激活祖先', (tester) async {
      final node = FocusNode();
      final next = FocusNode();
      addTearDown(node.dispose);
      addTearDown(next.dispose);
      final calls = <String>[];
      await host(
        tester,
        Column(
          children: [
            Div(
              event: Event(onTap: (_) => calls.add('outer'), onTapCancel: (_) => calls.add('outerCancel')),
              child: Div(
                key: key,
                focusNode: node,
                style: style(),
                event: Event(
                  config: activation,
                  onTap: (_) {
                    calls.add('tap');
                    next.requestFocus();
                    FocusManager.instance.applyFocusChangesIfNeeded();
                  },
                  onTapUp: (_) => calls.add('up'),
                  onTapCancel: (_) => calls.add('cancel'),
                ),
              ),
            ),
            Div(
              focusNode: next,
              style: style(),
              event: Event(config: activation, onTap: (_) => calls.add('next')),
            ),
          ],
        ),
      );
      await focus(tester, node);
      await tester.sendKeyEvent(enter);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(next.hasPrimaryFocus, isTrue);
      expect(colorOf(tester), base);
      expect(calls, ['tap', 'cancel', 'outerCancel']);
      await tester.sendKeyEvent(enter);
      expect(calls, ['tap', 'cancel', 'outerCancel', 'next']);
    });
  }

  testWidgets('TapUp 同步禁用不会为已释放的键盘会话再发送取消，也不继续激活', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    late DivElement element;
    final phases = <String>[];
    var keyUps = 0;
    await host(
      tester,
      Div(
        key: key,
        focusNode: node,
        style: style(),
        event: Event(
          config: activation,
          onTap: (_) => phases.add('tap'),
          onTapDown: (_) => phases.add('tapDown'),
          onTapUp: (event) {
            phases.add('tapUp');
            element.setDisabledForTest(true);
          },
          onTapCancel: (_) => phases.add('tapCancel'),
          onKeyUp: (_) => keyUps++,
        ),
      ),
    );
    element = tester.element<DivElement>(find.byKey(key));
    await focus(tester, node);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(phases, ['tapDown', 'tapUp']);
    expect(keyUps, 0);
    expect(colorOf(tester), base);
    expect(tester.takeException(), isNull);
  });
}
