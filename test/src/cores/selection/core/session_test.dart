import 'package:base_ui/base_ui.dart' show ElPointerEventDetails, ElTapEventDetails, ElDragEventDetails;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/selection/core/core.dart';
import 'package:base_ui/src/cores/selection/core/session.dart';

class _Backend implements SelectionBackend {
  final geometry = ValueNotifier<SelectionEndpointsInfo?>(null);
  final identity = Object();
  final applications = <Offset>[];
  bool selected = true;
  @override
  bool attached = true;
  @override
  bool enabled = true;
  @override
  Object get bindingIdentity => identity;
  @override
  bool get supportsCaret => true;
  @override
  bool get isCollapsed => false;
  @override
  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable => geometry;
  @override
  Iterable<Listenable> get geometryDependencies => const [];
  @override
  SelectionHit? hitTest(Offset global, {bool secondary = false}) => SelectionHit(value: global);
  @override
  bool isPositionSelected(Offset global) => selected;
  @override
  Object? prepareSelection(SelectionHit hit, SelectionUnit unit, {required bool extendFromAnchor}) => hit.value;
  @override
  bool isAnchorValid(Object anchor) => true;
  @override
  bool applySelection(Object anchor, Offset global, {required bool initial, required bool tap}) {
    applications.add(global);
    return true;
  }

  @override
  Object? prepareHandle(SelectionHandleSide side) => Object();
  @override
  ({bool changed, SelectionHandleSide side}) moveHandle(Object anchor, SelectionHandleSide side, Offset global) =>
      (changed: false, side: side);
  @override
  Object? capturePosition(SelectionHandleSide side) => Object();
  @override
  bool restorePosition(Object anchor, SelectionHandleSide side, Object position) => false;
  @override
  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin) => const [];
  @override
  void refreshGeometry() {}
  @override
  SelectionMagnifierFocus? magnifierLineGeometry(SelectionHandleSide? side) => null;
  @override
  void clearSelection() {}
}

ElPointerEventDetails _pointer(PointerEvent event) =>
    ElPointerEventDetails(originalEvent: event, globalPosition: event.position, localPosition: event.localPosition);

ElTapEventDetails _tap(PointerEvent event) =>
    ElTapEventDetails(originalEvent: event, globalPosition: event.position, localPosition: event.localPosition);

void _startDrag(SelectionSession session) {
  const down = PointerDownEvent(
    pointer: 71,
    position: Offset(10, 10),
    kind: PointerDeviceKind.mouse,
    buttons: kPrimaryButton,
  );
  session.events.onPointerDown!(_pointer(down));
  session.events.onTapDown!(_tap(down));
  session.events.onDragStart!(
    ElDragEventDetails(
      globalPosition: const Offset(30, 10),
      localPosition: const Offset(30, 10),
      originalEvent: const PointerMoveEvent(
        pointer: 71,
        position: Offset(30, 10),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryButton,
      ),
    ),
  );
}

void main() {
  test('原生菜单只在按下时聚焦落位，不注册次键手势或请求 Flutter 菜单', () {
    final backend = _Backend()..selected = false;
    final activations = <SelectionActivation>[];
    final session = SelectionSession(
      backend,
      policy: SelectionSessionPolicy(useNativeContextMenu: true, enableContextMenu: false),
      onActivate: (activation, _, _) => activations.add(activation),
    );
    addTearDown(session.dispose);
    addTearDown(backend.geometry.dispose);
    expect(session.events.onSecondaryTapDown, isNull);
    expect(session.events.onSecondaryTapUp, isNull);
    const down = PointerDownEvent(kind: PointerDeviceKind.mouse, buttons: kSecondaryButton, position: Offset(10, 10));
    final details = _pointer(down);
    session.events.onPointerDown!(details);
    expect(activations, [SelectionActivation.contextMenu]);
    expect(backend.applications, [down.position]);
    expect(details.propagationStopped, isTrue);
    expect(session.menuRequestListenable.value, isNull);
  });

  test('自定义菜单继续通过次键手势发送菜单请求', () {
    final backend = _Backend();
    final session = SelectionSession(backend, policy: SelectionSessionPolicy());
    addTearDown(session.dispose);
    addTearDown(backend.geometry.dispose);
    const down = PointerDownEvent(kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
    session.events.onSecondaryTapDown!(_tap(down));
    session.events.onSecondaryTapUp!(_tap(const PointerUpEvent(kind: PointerDeviceKind.mouse)));
    expect(session.menuRequestListenable.value, isNotNull);
  });

  testWidgets('构建期间同帧 show 再 hide，最后一次值立即生效且旧通知不能复活附属层', (tester) async {
    final backend = _Backend();
    final session = SelectionSession(backend, policy: SelectionSessionPolicy());
    addTearDown(() {
      session.dispose();
      backend.geometry.dispose();
    });
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          session.showChrome();
          session.hideChrome();
          expect(session.mobileChromeListenable.value, false);
          expect(session.toolbarVisibleListenable.value, false);
          return const SizedBox();
        },
      ),
    );
    await tester.pump();
    expect(session.mobileChromeListenable.value, false);
    expect(session.toolbarVisibleListenable.value, false);
  });

  testWidgets('构建期间内容失效完整结束待显示状态和菜单', (tester) async {
    final backend = _Backend();
    final session = SelectionSession(backend, policy: SelectionSessionPolicy());
    addTearDown(() {
      session.dispose();
      backend.geometry.dispose();
    });
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          session.showChrome();
          session.contextMenuOpen = true;
          session.contentChanged();
          return const SizedBox();
        },
      ),
    );
    await tester.pump();
    expect(session.mobileChrome, false);
    expect(session.toolbarVisible, false);
    expect(session.contextMenuOpen, false);
  });

  testWidgets('临时离树后同一 pointer 有效则继续选择，恢复时只回放一次', (tester) async {
    final backend = _Backend();
    final session = SelectionSession(backend, policy: SelectionSessionPolicy());
    addTearDown(() {
      session.dispose();
      backend.geometry.dispose();
    });
    _startDrag(session);
    expect(session.isPointerDragging, true);
    final before = backend.applications.length;
    session.suspend();
    session.attach();
    await tester.pump();
    expect(session.isPointerDragging, true);
    expect(backend.applications.length, before + 1);
    GestureBinding.instance.pointerRouter.route(
      const PointerUpEvent(pointer: 71, position: Offset(30, 10), kind: PointerDeviceKind.mouse),
    );
    expect(session.isPointerDragging, false);
  });

  testWidgets('离树期间已抬起的 pointer 在重新挂载时不会复活', (tester) async {
    final backend = _Backend();
    final session = SelectionSession(backend, policy: SelectionSessionPolicy());
    addTearDown(() {
      session.dispose();
      backend.geometry.dispose();
    });
    _startDrag(session);
    session.suspend();
    final before = backend.applications.length;
    GestureBinding.instance.pointerRouter.route(
      const PointerUpEvent(pointer: 71, position: Offset(30, 10), kind: PointerDeviceKind.mouse),
    );
    session.attach();
    await tester.pump();
    expect(session.isPointerDragging, false);
    expect(session.activePointer, isNull);
    expect(backend.applications.length, before);
  });
}
