import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/view_test_api.dart';
import '../support/components.dart';
import '../support/el_test_app.dart';
import '../support/portal.dart';
import '../support/selection.dart' show withSelectionProbe;

const _pageKey = ValueKey<String>('page');
const _pageTextKey = ValueKey<String>('page-text');
const _dialogTextKey = ValueKey<String>('dialog-text');
const _toolbarButtonKey = ValueKey<String>('selection-toolbar-button');
const _toolbarChildOverlayKey = ValueKey<String>('selection-toolbar-child-overlay');
const _dialogPanelKey = ValueKey('business-dialog-panel');
const _magnifierKey = ValueKey<String>('selection-magnifier');

class _TestControls extends TestComponents {
  const _TestControls();
  @override
  get floatingToolbarBuilder => null;
}

class _ToolbarControls extends _TestControls {
  const _ToolbarControls();

  @override
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove}) get floatingToolbarBuilder =>
      (context, items, {required isAbove}) {
        return ElTestPortal(
          child: Builder(
            builder: (context) => ElView(
              key: _toolbarButtonKey,
              style: const ElStyle(width: 80, height: 32, bgColor: Color(0xFF111111)),
              event: ElEvent(
                onTap: (_) {
                  ElTestPortal.of(context).show(
                    builder: (_) => const ElView(
                      key: _toolbarChildOverlayKey,
                      style: ElStyle(width: 96, height: 40, bgColor: Color(0xFF444444)),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      };
}

class _WideToolbarControls extends _TestControls {
  const _WideToolbarControls(this.onTap);

  final VoidCallback onTap;

  @override
  Widget Function(BuildContext, List<ElMenuItem>, {required bool isAbove}) get floatingToolbarBuilder =>
      (context, items, {required isAbove}) {
        return ElView(
          key: _toolbarButtonKey,
          style: const ElStyle(width: 220, height: 32, bgColor: Color(0xFF111111)),
          event: ElEvent(onTap: (_) => onTap()),
        );
      };
}

class _MagnifierComponents extends _TestControls {
  @override
  ({Size size, Widget Function({required Offset focalPointOffset, required double opacity}) build}) Function(
    BuildContext,
  )
  get magnifierBuilder =>
      (context) => (
        size: const Size(50, 30),
        build: ({required focalPointOffset, required opacity}) =>
            const ElView(key: _magnifierKey, style: ElStyle(width: 50, height: 30)),
      );
}

Widget _selectionWithControls({
  required ElComponents controls,
  required Widget child,
  bool showMagnifier = false,
  bool showToolbar = true,
}) => withSelectionProbe(
  showMagnifier ? _MagnifierComponents() : controls,
  ElDocsSelection(
    longPressDelay: const Duration(milliseconds: 10),
    longPressSelection: .paragraph,
    showHandles: true,
    showToolbar: showToolbar,
    child: child,
  ),
);

Widget _app({required Widget child, ElEvent? ancestorEvent, double width = 420, double height = 260}) {
  final overlay = ElTestPortal(
    child: SelectionChromeSlotHost(
      child: ElView(
        key: _pageKey,
        style: ElStyle(width: width, height: height, alignment: .topLeft),
        child: child,
      ),
    ),
  );
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ancestorEvent == null
            ? overlay
            : ElView(
                style: ElStyle(width: width, height: height),
                event: ancestorEvent,
                child: overlay,
              ),
      ),
    ),
  );
}

ElTestPortalState _host(WidgetTester tester) => ElTestPortal.of(tester.element(find.byKey(_pageKey)));

RenderSelectionView _selectionRenderOf(WidgetTester tester, Key textKey) {
  final textRender = tester.renderObject<ElRenderView>(find.byKey(textKey));
  RenderObject? node = textRender;
  while (node != null && node is! RenderSelectionView) {
    node = node.parent;
  }
  return node! as RenderSelectionView;
}

ElRenderView _handleSurface(WidgetTester tester, [Finder? handle]) {
  RenderObject? node = tester.renderObject(handle ?? find.byKey(selectionHandleVisualKey).first);
  while (node is! ElRenderView || node.event?.onDragStart == null) {
    node = node!.parent;
  }
  return node;
}

bool _handleIsHit(WidgetTester tester) {
  final handles = find.byKey(selectionHandleVisualKey);
  final viewport = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  for (var i = 0; i < handles.evaluate().length; i++) {
    final handle = handles.at(i);
    final visible = tester.getRect(handle).intersect(viewport);
    if (visible.isEmpty) continue;
    final surface = _handleSurface(tester, handle);
    if (tester.hitTestOnBinding(visible.center).path.any((entry) => identical(entry.target, surface))) return true;
  }
  return false;
}

Offset _visibleHandlePosition(WidgetTester tester, Finder handle) {
  // 左句柄允许伸出屏幕，真实触摸只能落在仍可见的部分。
  final viewport = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  final visible = tester.getRect(handle).intersect(viewport);
  expect(visible.isEmpty, isFalse, reason: '前置：句柄必须有可触摸的屏幕内部分');
  return visible.center;
}

Future<void> _showMobileChrome(WidgetTester tester, Key textKey) async {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
  // 工具条等待系统文本动作查询完成，测试中以空动作清单明确结束查询。
  messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
  addTearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(SystemChannels.processText, null);
  });

  final center = tester.getTopLeft(find.byKey(textKey)) + const Offset(32, 16);
  final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
  addTearDown(gesture.removePointer);
  await gesture.down(center);
  final render = _selectionRenderOf(tester, textKey);
  await tester.pump(const Duration(milliseconds: 10));
  await tester.pump();
  expect(render.session.endpointsListenable.value, isNotNull);
  expect(render.session.mobileChrome, isTrue);
  await gesture.up();
  await tester.pump();
  await tester.pumpAndSettle();
  expect(find.byKey(selectionHandleVisualKey), findsWidgets);
}

void main() {
  testWidgets('页面句柄独立挂载，后开的 dialog 遮挡句柄，清选区后摘除', (tester) async {
    final controller = ElSelectionController();
    await tester.pumpWidget(
      _app(
        child: ElDocsSelection(
          longPressDelay: const Duration(milliseconds: 10),
          longPressSelection: .paragraph,
          showHandles: true,
          showToolbar: false,

          controller: controller,
          child: const ElView(
            key: _pageTextKey,
            style: ElStyle(width: 240, padding: .all(8)),
            child: 'alpha beta gamma',
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final host = _host(tester);
    expect(find.byKey(_dialogPanelKey), findsNothing, reason: '选区不创建旧弹层 entry');
    expect(_handleIsHit(tester), isTrue);

    final dialog = host.show(
      align: .topLeft,
      builder: (_) => KeyedSubtree(
        key: _dialogPanelKey,
        child: SelectionChromeSlotHost(
          child: const ElView(style: ElStyle(width: 420, height: 260, bgColor: Color(0x22000000))),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(_dialogPanelKey), findsOneWidget);
    expect(_handleIsHit(tester), isFalse, reason: 'dialog 必须遮挡页面句柄，句柄不能越到业务弹窗上方');

    dialog.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byKey(_dialogPanelKey), findsNothing);
    expect(_handleIsHit(tester), isTrue, reason: 'dialog 关闭后页面句柄恢复命中');

    controller.clear();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byKey(selectionHandleVisualKey), findsNothing, reason: '选区清理必须摘除独立句柄层');
    expect(find.byKey(_dialogPanelKey), findsNothing);
  });

  testWidgets('dialog 内句柄位于独立内容宿主，层序改变后仍可命中', (tester) async {
    await tester.pumpWidget(_app(child: const ElView(child: 'page')));
    final host = _host(tester);
    final pageContext = tester.element(find.byKey(_pageKey));
    final dialog = host.show(
      align: .topLeft,
      builder: (_) => KeyedSubtree(
        key: _dialogPanelKey,
        child: SelectionChromeSlotHost(
          child: ElView(
            style: const ElStyle(width: 260, height: 120, padding: .all(8)),
            child: ElDocsSelection(
              longPressDelay: const Duration(milliseconds: 10),
              longPressSelection: .paragraph,
              showHandles: true,
              showToolbar: false,

              child: const ElView(key: _dialogTextKey, style: ElStyle(width: 220), child: 'dialog alpha beta'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await _showMobileChrome(tester, _dialogTextKey);

    expect(dialog.isOpen, isTrue);
    expect(find.byKey(_dialogPanelKey), findsOneWidget);
    expect(_handleIsHit(tester), isTrue, reason: 'dialog 正文不得遮挡本内容宿主的句柄');
    RenderObject? ancestor = _handleSurface(tester);
    while (ancestor != null) {
      expect(ancestor, isNot(isA<RenderSelectionView>()), reason: '操作层不能被正文渲染盒裁剪');
      ancestor = ancestor.parent;
    }

    final overlay = Overlay.of(pageContext);
    final peer = OverlayEntry(
      builder: (_) => Positioned(left: 600, top: 400, child: ElView(style: ElStyle(width: 20, height: 20))),
    );
    overlay.insert(peer);
    await tester.pump();
    expect(_handleIsHit(tester), isTrue);
    peer.remove();
    peer.dispose();
    await tester.pump();
    expect(find.byKey(_dialogPanelKey), findsOneWidget);
    expect(_handleIsHit(tester), isTrue, reason: '层序变化后句柄继续随 dialog 内容命中');
  });

  // 工具条由 FollowerLayer 跟随定位，子浮层保持原声明上下文。
  testWidgets('独立工具条保留 dialog 上下文，dialog 关闭时子弹层一并摘除', (tester) async {
    await tester.pumpWidget(_app(child: const ElView(child: 'page')));
    final host = _host(tester);
    final dialog = host.show(
      align: .topLeft,
      builder: (_) => KeyedSubtree(
        key: _dialogPanelKey,
        child: SelectionChromeSlotHost(
          child: ElView(
            style: const ElStyle(width: 280, height: 140, padding: .all(8)),
            child: _selectionWithControls(
              controls: const _ToolbarControls(),
              child: const ElView(key: _dialogTextKey, style: ElStyle(width: 220), child: 'dialog alpha beta'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await _showMobileChrome(tester, _dialogTextKey);
    expect(find.byKey(selectionToolbarKey), findsOneWidget);
    await tester.tap(find.byKey(_toolbarButtonKey));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(_toolbarChildOverlayKey), findsOneWidget);
    expect(find.byKey(_toolbarChildOverlayKey).hitTestable(), findsOneWidget);
    expect(
      find.ancestor(of: find.byKey(_toolbarChildOverlayKey), matching: find.byKey(_dialogPanelKey)),
      findsOneWidget,
      reason: '工具条子浮层仍属于 dialog 的声明式子树',
    );

    dialog.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byKey(_dialogPanelKey), findsNothing, reason: 'dialog 关闭必须级联关闭工具条子弹层');
    expect(find.byKey(selectionToolbarKey), findsNothing);
    expect(find.byKey(_toolbarChildOverlayKey), findsNothing);
  });

  testWidgets('dialog 隐藏和退场时关闭独立句柄，恢复可见后重新挂载', (tester) async {
    await tester.pumpWidget(_app(child: const ElView(child: 'page')));
    final host = _host(tester);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final dialog = host.show(
      align: .topLeft,
      exitDuration: const Duration(milliseconds: 300),
      builder: (_) => KeyedSubtree(
        key: _dialogPanelKey,
        child: ValueListenableBuilder<bool>(
          valueListenable: shown,
          builder: (context, visible, _) => SelectionChromeSlotHost(
            // 弹层关闭后进入退场，独立句柄随之关闭。
            enabled: visible && ElTestPortal.isOpenOf(context),
            child: Offstage(
              offstage: !visible,
              child: ElDocsSelection(
                longPressDelay: const Duration(milliseconds: 10),
                longPressSelection: .paragraph,
                showHandles: true,
                showToolbar: false,

                child: const ElView(key: _dialogTextKey, style: ElStyle(width: 220), child: 'dialog alpha beta'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await _showMobileChrome(tester, _dialogTextKey);
    expect(_handleIsHit(tester), isTrue);
    expect(find.byKey(_dialogPanelKey), findsOneWidget);

    shown.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(_handleIsHit(tester), isFalse, reason: '隐藏内容的句柄不能逃到页面宿主继续命中');

    shown.value = true;
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(selectionHandleVisualKey), findsWidgets, reason: '恢复可见且仍有选区时重新挂回原内容宿主');
    expect(_handleIsHit(tester), isTrue);
    dialog.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byKey(_dialogTextKey), findsOneWidget, reason: '前置：正文仍处于 300ms 退场保活窗口');
    expect(find.byKey(selectionHandleVisualKey), findsNothing, reason: '正文仍 mounted 也不能在退场期间恢复句柄');
  });

  testWidgets('handle 命中只拦截自身，chrome 非 handle 区域继续穿透到底层', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _app(
        child: ElView(
          style: const ElStyle(width: 420, height: 260, alignment: .topLeft),
          event: ElEvent(onTap: (_) => taps.add('page')),
          child: ElDocsSelection(
            longPressDelay: const Duration(milliseconds: 10),
            longPressSelection: .paragraph,
            showHandles: true,
            showToolbar: false,

            child: const ElView(
              key: _pageTextKey,
              style: ElStyle(width: 240, padding: .all(8)),
              child: 'alpha beta',
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    await tester.tapAt(_visibleHandlePosition(tester, find.byKey(selectionHandleVisualKey).first));
    await tester.pump();
    expect(taps, isEmpty, reason: 'handle 自身应接管拖动入口，不能把同一次 pointer 传到底层页面。');

    await tester.tapAt(tester.getBottomRight(find.byKey(_pageKey)) - const Offset(12, 12));
    await tester.pump();
    expect(taps, ['page'], reason: 'chrome 全屏承载层除 handle/toolbar 自身外必须保持指针穿透。');
  });

  testWidgets('handle 开始拖选后独占指针，祖先后续 raw、Drag 与 Tap 全部停止', (tester) async {
    var pointerDown = 0;
    var pointerMove = 0;
    var pointerUp = 0;
    var dragStart = 0;
    var dragUpdate = 0;
    var dragEnd = 0;
    var taps = 0;
    await tester.pumpWidget(
      _app(
        ancestorEvent: ElEvent(
          onPointerDown: (_) => pointerDown++,
          onPointerMove: (_) => pointerMove++,
          onPointerUp: (_) => pointerUp++,
          onDragStart: (_) => dragStart++,
          onDragUpdate: (_) => dragUpdate++,
          onDragEnd: (_) => dragEnd++,
          onTap: (_) => taps++,
        ),
        child: ElDocsSelection(
          longPressDelay: const Duration(milliseconds: 10),
          longPressSelection: .paragraph,
          showHandles: true,
          showToolbar: false,

          child: const ElView(
            key: _pageTextKey,
            style: ElStyle(width: 240, padding: .all(8)),
            child: 'alpha beta gamma',
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    pointerDown = pointerMove = pointerUp = dragStart = dragUpdate = dragEnd = taps = 0;

    final render = _selectionRenderOf(tester, _pageTextKey);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
    addTearDown(gesture.removePointer);
    await gesture.down(_visibleHandlePosition(tester, find.byKey(selectionHandleVisualKey).first));
    expect(render.session.isHandleDragInProgress, isFalse);
    await gesture.moveBy(const Offset(32, 0));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isTrue, reason: '前置：真实句柄必须已认领拖动');
    await gesture.up();
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isFalse);

    expect(pointerDown, 0, reason: 'handle 应阻止当前 raw down 继续交给祖先。');
    expect(pointerMove, 0, reason: 'handle 认领后祖先必须失去后续 raw pointer。');
    expect(pointerUp, 0, reason: 'handle 认领后祖先必须失去 terminal raw pointer。');
    expect((dragStart, dragUpdate, dragEnd), (0, 0, 0), reason: 'handle 拖选不能同时激活祖先 Drag。');
    expect(taps, 0, reason: 'handle 拖选不能在抬手时误触祖先 Tap。');
  });

  testWidgets('selection context 卸载时摘除独立句柄层并清理 handle pointer route', (tester) async {
    var visible = true;
    late StateSetter update;
    await tester.pumpWidget(
      _app(
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return visible
                ? ElDocsSelection(
                    longPressDelay: const Duration(milliseconds: 10),
                    longPressSelection: .paragraph,
                    showHandles: true,
                    showToolbar: false,

                    child: const ElView(
                      key: _pageTextKey,
                      style: ElStyle(width: 240, padding: .all(8)),
                      child: 'alpha beta gamma',
                    ),
                  )
                : const ElView(key: ValueKey<String>('replacement'), child: 'replacement');
          },
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    expect(find.byKey(_dialogPanelKey), findsNothing);

    final render = _selectionRenderOf(tester, _pageTextKey);
    const pointer = 991;
    final handlePosition = render.session.endpointsListenable.value!.end.globalBottom;
    render.session.beginHandleDrag(
      SelectionHandleSide.end,
      handlePosition,
      pointer: pointer,
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    expect((render.session.isHandleDragInProgress || render.session.isPointerDragging), isTrue);

    update(() => visible = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(
      (render.session.isHandleDragInProgress || render.session.isPointerDragging),
      isFalse,
      reason: 'context dispose 必须清掉 handle/global pointer route。',
    );
    expect(find.byKey(selectionHandleVisualKey), findsNothing, reason: 'context dispose 必须摘除独立句柄层');
    expect(find.byKey(_dialogPanelKey), findsNothing);

    GestureBinding.instance.pointerRouter.route(
      PointerUpEvent(pointer: pointer, kind: PointerDeviceKind.touch, position: handlePosition),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('replacement')), findsOneWidget);
  });

  testWidgets('滚动一帧内 selection chrome handle 跟随端点全局位置', (tester) async {
    final scrollController = ScrollController();
    await tester.pumpWidget(
      _app(
        child: ElView(
          style: ElStyle(width: 420, height: 120),
          child: ElDocsSelection(
            longPressDelay: const Duration(milliseconds: 10),
            longPressSelection: .paragraph,
            showHandles: true,
            showToolbar: false,

            child: ElScroll(
              controller: scrollController,
              children: const [
                ElView(
                  key: _pageTextKey,
                  style: ElStyle(width: 260, padding: .all(8)),
                  child: 'alpha beta gamma',
                ),
                ElView(
                  style: ElStyle(width: 260, padding: .all(8)),
                  child: 'row 1 selectable text',
                ),
                ElView(
                  style: ElStyle(width: 260, padding: .all(8)),
                  child: 'row 2 selectable text',
                ),
                ElView(
                  style: ElStyle(width: 260, padding: .all(8)),
                  child: 'row 3 selectable text',
                ),
                ElView(
                  style: ElStyle(width: 260, padding: .all(8)),
                  child: 'row 4 selectable text',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final render = _selectionRenderOf(tester, _pageTextKey);
    final beforeHandleTop = tester.getRect(find.byKey(selectionHandleVisualKey).first).top;
    final beforeEndpointY = render.session.endpointsListenable.value!.start.globalPosition.dy;

    const scrollDelta = 24.0;
    scrollController.jumpTo(scrollController.offset + scrollDelta);
    await tester.pump();

    final afterHandleTop = tester.getRect(find.byKey(selectionHandleVisualKey).first).top;
    final afterEndpointY = render.session.endpointsListenable.value!.start.globalPosition.dy;
    expect(beforeEndpointY - afterEndpointY, closeTo(scrollDelta, 2.0));
    expect(beforeHandleTop - afterHandleTop, closeTo(scrollDelta, 2.0), reason: 'chrome handle 必须在同一 pump 内追上滚动后的端点。');
  });

  testWidgets('transform 变化一帧内 selection chrome handle 跟随端点全局位置', (tester) async {
    var dx = 0.0;
    late StateSetter update;
    await tester.pumpWidget(
      _app(
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return ElView(
              style: ElStyle(transform: .translate(dx, 0)),
              child: ElDocsSelection(
                longPressDelay: const Duration(milliseconds: 10),
                longPressSelection: .paragraph,
                showHandles: true,
                showToolbar: false,

                child: const ElView(
                  key: _pageTextKey,
                  style: ElStyle(width: 240, padding: .all(8)),
                  child: 'alpha beta gamma',
                ),
              ),
            );
          },
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final render = _selectionRenderOf(tester, _pageTextKey);
    final beforeHandleLeft = tester.getRect(find.byKey(selectionHandleVisualKey).first).left;
    final beforeEndpointX = render.session.endpointsListenable.value!.start.globalPosition.dx;

    const transformDelta = 32.0;
    update(() => dx = transformDelta);
    await tester.pump();

    final afterHandleLeft = tester.getRect(find.byKey(selectionHandleVisualKey).first).left;
    final afterEndpointX = render.session.endpointsListenable.value!.start.globalPosition.dx;
    expect(afterEndpointX - beforeEndpointX, closeTo(transformDelta, 2.0));
    expect(
      afterHandleLeft - beforeHandleLeft,
      closeTo(transformDelta, 2.0),
      reason: 'chrome handle 必须在同一 pump 内追上 transform 后的端点。',
    );
  });

  testWidgets('clip 与 transform 变化一帧内 selection chrome handle 跟随可见性', (tester) async {
    var dy = 0.0;
    late StateSetter update;
    await tester.pumpWidget(
      _app(
        child: ElDocsSelection(
          longPressDelay: const Duration(milliseconds: 10),
          longPressSelection: .paragraph,
          showHandles: true,
          showToolbar: false,

          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return ElView(
                style: const ElStyle(width: 260, height: 36, clipBehavior: Clip.hardEdge, alignment: .topLeft),
                child: ElView(
                  style: ElStyle(transform: .translate(0, dy)),
                  child: const ElView(
                    key: _pageTextKey,
                    style: ElStyle(width: 240, padding: .all(8)),
                    child: 'alpha beta gamma',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final render = _selectionRenderOf(tester, _pageTextKey);
    expect(render.session.endpointsListenable.value!.start.visible, isTrue);
    expect(render.session.endpointsListenable.value!.end.visible, isTrue);

    update(() => dy = 72);
    await tester.pump();

    expect(render.session.endpointsListenable.value!.start.visible, isFalse);
    expect(render.session.endpointsListenable.value!.end.visible, isFalse);
  });

  testWidgets('原生 Transform retained layer 移出 ClipRect 后 chrome 同帧停止绘制与命中', (tester) async {
    var dy = 0.0;
    late StateSetter update;
    final document = RepaintBoundary(
      child: ElDocsSelection(
        longPressDelay: const Duration(milliseconds: 10),
        longPressSelection: .paragraph,
        showHandles: true,
        showToolbar: false,

        child: const ElView(
          key: _pageTextKey,
          style: ElStyle(width: 240, padding: .all(8)),
          child: 'alpha beta gamma',
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        child: ElView(
          style: ElStyle(clipBehavior: .hardEdge),
          child: ElView(
            style: ElStyle(width: 260, height: 36),
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return ElView(
                  style: ElStyle(transform: ElTransform.translate(0, dy)),
                  child: document,
                );
              },
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final render = _selectionRenderOf(tester, _pageTextKey);
    final initialGesture = await tester.createGesture(kind: PointerDeviceKind.touch);
    addTearDown(initialGesture.removePointer);
    await initialGesture.down(_visibleHandlePosition(tester, find.byKey(selectionHandleVisualKey).first));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isFalse);
    await initialGesture.moveBy(const Offset(3, 0));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isFalse, reason: '阈值内不认领句柄拖动');
    await initialGesture.moveBy(const Offset(5, 0));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isTrue, reason: '可见句柄超过阈值后认领拖动');
    await initialGesture.up();
    await tester.pump();

    update(() => dy = 80);
    await tester.pump();

    final hiddenGesture = await tester.createGesture(kind: PointerDeviceKind.touch);
    addTearDown(hiddenGesture.removePointer);
    await hiddenGesture.down(_visibleHandlePosition(tester, find.byKey(selectionHandleVisualKey).first));
    await hiddenGesture.moveBy(const Offset(8, 0));
    await tester.pump();
    expect(
      (render.session.isHandleDragInProgress || render.session.isPointerDragging),
      isFalse,
      reason: '正文 retained layer 已完全移出静态 clip，overlay handle 不能继续悬空命中',
    );
    await hiddenGesture.up();
  });

  testWidgets('retained scale 变化时 handle 与 toolbar 跟随锚点但保持屏幕逻辑尺寸', (tester) async {
    var scale = 1.0;
    var angle = 0.0;
    late StateSetter update;
    var taps = 0;
    final document = RepaintBoundary(
      child: _selectionWithControls(
        controls: _WideToolbarControls(() => taps++),
        child: const ElView(
          key: _pageTextKey,
          style: ElStyle(width: 180, padding: .all(8)),
          child: 'alpha beta gamma',
        ),
      ),
    );
    await tester.pumpWidget(
      _app(
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return ElView(
              style: ElStyle(
                transform: ElTransform.matrix4(
                  Matrix4.diagonal3Values(scale, scale, 1)..rotateZ(angle),
                  origin: .topLeft,
                ),
              ),
              child: document,
            );
          },
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final beforeHandle = tester.getRect(find.byKey(selectionHandleVisualKey).first);
    final beforeToolbar = tester.getRect(find.byKey(_toolbarButtonKey));

    update(() => scale = 2.0);
    await tester.pump();

    final afterHandle = tester.getRect(find.byKey(selectionHandleVisualKey).first);
    final afterToolbar = tester.getRect(find.byKey(_toolbarButtonKey));
    expect(afterHandle.size, equals(beforeHandle.size), reason: 'handle 不得被 follower 的 scale 再放大');
    expect(afterToolbar.size, equals(beforeToolbar.size), reason: 'toolbar 保持平台逻辑尺寸而非随正文 scale');
    expect(afterToolbar.width, closeTo(220, 0.1));
    await tester.tapAt(afterToolbar.center);
    await tester.pump();
    expect(taps, 1, reason: 'unit-space counter transform 后命中矩阵必须与视觉一致');
    final render = _selectionRenderOf(tester, _pageTextKey);
    final handleGesture = await tester.createGesture(kind: PointerDeviceKind.touch);
    addTearDown(handleGesture.removePointer);
    await handleGesture.down(afterHandle.center);
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isFalse);
    await handleGesture.moveBy(const Offset(3, 0));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isFalse, reason: '正文缩放不能改变屏幕拖动阈值');
    await handleGesture.moveBy(const Offset(5, 0));
    await tester.pump();
    expect(render.session.isHandleDragInProgress, isTrue, reason: 'scale 后 handle 命中也必须使用 counter-linear 矩阵');
    await handleGesture.up();
    await tester.pump();

    update(() {
      scale = 1.0;
      angle = 0.3;
    });
    await tester.pump();
    final rotatedHandle = tester.getRect(find.byKey(selectionHandleVisualKey).first);
    final rotatedToolbar = tester.getRect(find.byKey(_toolbarButtonKey));
    expect(rotatedHandle.width, closeTo(beforeHandle.width, 0.1));
    expect(rotatedHandle.height, closeTo(beforeHandle.height, 0.1));
    expect(rotatedToolbar.width, closeTo(beforeToolbar.width, 0.1));
    expect(rotatedToolbar.height, closeTo(beforeToolbar.height, 0.1));
  });

  testWidgets('右对齐窄文档 的宽 toolbar 可越过 follower 盒左缘并钳在屏幕内', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        width: 800,
        child: ElView(
          style: const ElStyle(width: 800, alignment: .centerRight),
          child: _selectionWithControls(
            controls: _WideToolbarControls(() => taps++),
            child: const ElView(
              key: _pageTextKey,
              style: ElStyle(width: 80, padding: .all(8)),
              child: 'alpha beta',
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final toolbar = tester.getRect(find.byKey(_toolbarButtonKey));
    expect(toolbar.left, greaterThanOrEqualTo(0));
    expect(toolbar.right, lessThanOrEqualTo(800));
    expect(toolbar.width, closeTo(220, 0.1));
    await tester.tapAt(toolbar.topRight - const Offset(4, -4));
    await tester.pump();
    expect(taps, 1, reason: '超出窄文档 自身盒的右侧动作仍必须可命中');
  });

  testWidgets('toolbar 本体宽于安全视口时按视口收缩而不是继续越屏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(160, 300);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      _app(
        width: 160,
        height: 200,
        child: ElView(
          style: const ElStyle(width: 160, alignment: .centerRight),
          child: _selectionWithControls(
            controls: _WideToolbarControls(() {}),
            child: const ElView(
              key: _pageTextKey,
              style: ElStyle(width: 80, padding: .all(8)),
              child: 'alpha beta',
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final toolbar = tester.getRect(find.byKey(_toolbarButtonKey));
    expect(toolbar.left, greaterThanOrEqualTo(0));
    expect(toolbar.right, lessThanOrEqualTo(160));
    expect(toolbar.width, lessThanOrEqualTo(160));
  });

  testWidgets('scale 下 magnifier 保持固定屏幕尺寸与全局中心', (tester) async {
    await tester.pumpWidget(
      _app(
        child: ElView(
          style: ElStyle(transform: ElTransform.scale(2), transformOrigin: Alignment.topLeft),
          child: _selectionWithControls(
            controls: const _TestControls(),
            showMagnifier: true,
            showToolbar: false,
            child: const ElView(
              key: _pageTextKey,
              style: ElStyle(width: 180, padding: .all(8)),
              child: 'alpha beta gamma',
            ),
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final render = _selectionRenderOf(tester, _pageTextKey);
    render.session.beginHandleDrag(
      SelectionHandleSide.end,
      render.session.endpointsListenable.value!.end.globalBottom + const Offset(0, 10),
      pointer: 811,
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();

    final magnifier = tester.getRect(find.byKey(_magnifierKey));
    expect(magnifier.size, const Size(50, 30));
    expect(magnifier.center.dx, closeTo(render.session.endpointsListenable.value!.end.globalBottom.dx, 0.1));
    expect(
      magnifier.center.dy,
      closeTo(
        (render.session.endpointsListenable.value!.end.globalPosition.dy +
                render.session.endpointsListenable.value!.end.lineHeight / 2 -
                42)
            .clamp(15, 585),
        0.1,
      ),
    );
  });

  testWidgets('magnifier 使用独立选区宿主和全局坐标，随页面内容留在 dialog 下方', (tester) async {
    await tester.pumpWidget(
      _app(
        child: _selectionWithControls(
          controls: const _TestControls(),
          showMagnifier: true,
          showToolbar: false,
          child: const ElView(
            key: _pageTextKey,
            style: ElStyle(width: 240, padding: .all(8)),
            child: 'alpha beta gamma',
          ),
        ),
      ),
    );

    await _showMobileChrome(tester, _pageTextKey);
    final host = _host(tester);
    final render = _selectionRenderOf(tester, _pageTextKey);
    final handlePosition = render.session.endpointsListenable.value!.end.globalBottom + const Offset(0, 10);
    render.session.beginHandleDrag(
      SelectionHandleSide.end,
      handlePosition,
      pointer: 733,
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();

    expect(find.byKey(_magnifierKey), findsOneWidget);
    expect(find.byKey(_dialogPanelKey), findsNothing);
    final rect = tester.getRect(find.byKey(_magnifierKey));
    expect(rect.center.dx, closeTo(handlePosition.dx, 0.1));
    expect(
      rect.center.dy,
      closeTo(
        (render.session.endpointsListenable.value!.end.globalPosition.dy +
                render.session.endpointsListenable.value!.end.lineHeight / 2 -
                42)
            .clamp(15, 585),
        0.1,
      ),
    );

    final dialog = host.show(
      align: .topLeft,
      builder: (_) => KeyedSubtree(
        key: _dialogPanelKey,
        child: SelectionChromeSlotHost(
          child: const ElView(style: ElStyle(width: 420, height: 260, bgColor: Color(0x22000000))),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_dialogPanelKey), findsOneWidget);
    expect(_handleIsHit(tester), isFalse, reason: 'magnifier 与句柄共用页面附属层，整层留在 dialog 下方');
    dialog.close();
  });
}
