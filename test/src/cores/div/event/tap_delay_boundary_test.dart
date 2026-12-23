import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;
import 'package:base_ui/src/cores/div/event/dispatcher.dart' show EventDispatcher;
import 'package:base_ui/src/cores/div/event/event.dart' show GestureDetailsAccess;

import '../support/dispatcher_test_host.dart';

const _timeout = Timeout(Duration(seconds: 1));

void main() {
  setUp(EventDispatcher.debugReset);

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('$kind 父节点等待双击只延后自身，后代单击立即执行', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final calls = <String>[];
      host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('parent'), onDoubleTap: (_) {});
      host.leafDispatcher.event = ElEvent(onTap: (_) => calls.add('child'));
      host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10), kind: kind);
      expect(calls, ['child']);
      await tester.pump(const Duration(milliseconds: 299));
      expect(calls, ['child']);
      await tester.pump(const Duration(milliseconds: 1));
      expect(calls, ['child', 'parent']);
    }, timeout: _timeout);
  }

  testWidgets('父节点双击只取消自己的单击，不吞掉后代两次单击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(
      onTap: (_) => calls.add('parent-tap'),
      onDoubleTap: (_) => calls.add('parent-double'),
    );
    host.leafDispatcher.event = ElEvent(onTap: (_) => calls.add('child'));
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 40));
    host.tap(pointer: 2, downTime: const Duration(milliseconds: 50), upTime: const Duration(milliseconds: 60));
    expect(calls, ['child', 'parent-double', 'child']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['child', 'parent-double', 'child']);
  }, timeout: _timeout);

  testWidgets('后代停止传播时，不登记父节点的延迟单击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('parent'), onDoubleTap: (_) {});
    host.leafDispatcher.event = ElEvent(
      onTap: (event) {
        calls.add('child');
        event.stopPropagation();
      },
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['child']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['child']);
  }, timeout: _timeout);

  testWidgets('不同连击窗口各自计时，不等待其它节点的 onTap', (tester) async {
    final host = DispatcherTestHost.chain(depth: 3);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('root'));
    host.dispatchers[1].event = ElEvent(
      config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 40)),
      onTap: (_) => calls.add('parent'),
      onDoubleTap: (_) {},
    );
    host.leafDispatcher.event = ElEvent(
      config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 80)),
      onTap: (_) => calls.add('child'),
      onDoubleTap: (_) {},
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['root']);
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['root', 'parent']);
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['root', 'parent', 'child']);
  }, timeout: _timeout);

  testWidgets('子节点忽略等待不被父节点覆盖，父节点也不继承子节点的忽略配置', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('parent'), onDoubleTap: (_) {});
    host.leafDispatcher.event = ElEvent(
      config: const ElEventConfig(ignoreDoubleTapDelay: true),
      onTap: (_) => calls.add('child'),
      onDoubleTap: (_) {},
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['child']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['child', 'parent']);
  }, timeout: _timeout);

  testWidgets('父节点忽略等待立即执行，子节点仍独立等待', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(
      config: const ElEventConfig(ignoreDoubleTapDelay: true),
      onTap: (_) => calls.add('parent'),
      onDoubleTap: (_) {},
    );
    host.leafDispatcher.event = ElEvent(onTap: (_) => calls.add('child'), onDoubleTap: (_) {});
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['parent']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['parent', 'child']);
  }, timeout: _timeout);

  testWidgets('只监听连击的中间节点不会阻塞单击冒泡', (tester) async {
    final host = DispatcherTestHost.chain(depth: 3);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('root'));
    host.dispatchers[1].event = ElEvent(onDoubleTap: (_) => calls.add('double'));
    host.leafDispatcher.event = ElEvent(onTap: (_) => calls.add('child'));
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['child', 'root']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['child', 'root']);
  }, timeout: _timeout);

  testWidgets('后代阻止默认动作与保留焦点的标记传到延迟父节点', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    (bool, bool)? inherited;
    host.rootDispatcher.event = ElEvent(
      onTap: (event) {
        inherited = (event.defaultPrevented, event.focusPreserved);
        calls.add('parent');
      },
      onDoubleTap: (_) {},
    );
    host.leafDispatcher.event = ElEvent(
      onTap: (event) {
        event.preventDefault();
        event.preserveFocus();
        calls.add('child');
      },
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['child']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['child', 'parent']);
    expect(inherited, (true, true));
  }, timeout: _timeout);

  testWidgets('延迟的子节点 stopPropagation 不追溯撤销父节点 onTap', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(
      config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 40)),
      onTap: (_) => calls.add('parent'),
      onDoubleTap: (_) {},
    );
    host.leafDispatcher.event = ElEvent(
      config: const ElEventConfig(doubleTapInterval: Duration(milliseconds: 80)),
      onTap: (event) {
        calls.add('child');
        event.stopPropagation();
      },
      onDoubleTap: (_) {},
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['parent']);
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['parent', 'child']);
  }, timeout: _timeout);

  testWidgets('子节点双击只抑制自身 onTap，祖先两次单击保持即时执行', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = ElEvent(onTap: (_) => calls.add('parent'));
    host.leafDispatcher.event = ElEvent(
      onTap: (_) => calls.add('child-tap'),
      onDoubleTap: (_) => calls.add('child-double'),
    );
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, ['parent']);
    await tester.pump(const Duration(milliseconds: 40));
    host.tap(pointer: 2, downTime: const Duration(milliseconds: 50), upTime: const Duration(milliseconds: 60));
    expect(calls, ['parent', 'child-double', 'parent']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['parent', 'child-double', 'parent']);
  }, timeout: _timeout);

  testWidgets('自身 onTap 等待期间，两层的原始指针与 TapDown、TapUp 均立即派发', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    for (var index = 0; index < host.dispatchers.length; index++) {
      final name = index == 0 ? 'parent' : 'child';
      host.dispatchers[index].event = ElEvent(
        onPointerDown: (_) => calls.add('$name.pointerDown'),
        onTapDown: (_) => calls.add('$name.tapDown'),
        onPointerUp: (_) => calls.add('$name.pointerUp'),
        onTapUp: (_) => calls.add('$name.tapUp'),
        onTap: (_) => calls.add('$name.tap'),
        onDoubleTap: index == 1 ? (_) {} : null,
      );
    }
    host.tap(pointer: 1, downTime: Duration.zero, upTime: const Duration(milliseconds: 10));
    expect(calls, [
      'child.pointerDown',
      'parent.pointerDown',
      'child.tapDown',
      'parent.tapDown',
      'child.pointerUp',
      'parent.pointerUp',
      'child.tapUp',
      'parent.tapUp',
      'parent.tap',
    ]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls.last, 'child.tap');
  }, timeout: _timeout);
}
