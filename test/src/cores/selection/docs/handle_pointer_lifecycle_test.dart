import 'package:flutter/foundation.dart';

import '../support/selection.dart' show withSelectionInteraction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/view_test_api.dart';
import '../support/el_test_app.dart';

final _textKey = ValueKey('handle-pointer-text');

ElSelectionBehavior _platformControls() => defaultTargetPlatform == TargetPlatform.iOS
    ? const ElSelectionBehavior(
        showHandles: true,
        showMagnifier: true,
        showToolbar: true,
        longPressDelay: Duration(milliseconds: 500),
        longPressHaptics: true,
        hideDraggedHandle: true,
      )
    : const ElSelectionBehavior(
        showHandles: true,
        showMagnifier: true,
        showToolbar: true,
        longPressHaptics: true,
        hideHandlesWhileScrolling: true,
        hideDraggedHandle: true,
        hideHandleBehindMagnifier: true,
      );

const _mobilePlatforms = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

Widget _app(ElSelectionController controller, ElSelectionBehavior controls) {
  return ElTestApp(
    home: Align(
      alignment: .topLeft,
      child: Padding(
        padding: EdgeInsets.all(80),
        child: SizedBox(
          width: 480,
          height: 180,
          child: withSelectionInteraction(
            controls,
            ElDocsSelection(
              controller: controller,
              child: ElView(
                key: _textKey,
                style: ElStyle(width: 460, height: 120, fontSize: 20, lineHeight: 1.4),
                child: 'alpha beta gamma delta epsilon zeta',
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<RenderSelectionView> _selectWord(
  WidgetTester tester,
  ElSelectionController controller,
  ElSelectionBehavior controls, {
  bool middleWord = false,
}) async {
  await tester.pumpWidget(_app(controller, controls));
  await tester.pumpAndSettle();
  final gesture = await tester.createGesture(kind: .touch);
  addTearDown(gesture.removePointer);
  await gesture.down(tester.getTopLeft(find.byKey(_textKey)) + Offset(middleWord ? 145 : 18, 14));
  await tester.pump(Duration(milliseconds: 550));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
  expect(controller.text, middleWord ? 'beta' : 'alpha');
  expect(find.byKey(selectionHandleVisualKey), findsNWidgets(2));
  RenderObject? render = tester.renderObject(find.byKey(_textKey));
  while (render is! RenderSelectionView) {
    render = render!.parent;
  }
  return render;
}

Future<TestGesture> _grabEndHandle(WidgetTester tester, RenderSelectionView render) async {
  final gesture = await tester.createGesture(kind: .touch);
  addTearDown(gesture.removePointer);
  await gesture.down(tester.getCenter(find.byKey(selectionHandleVisualKey).last));
  await tester.pump();
  expect(render.isHandleDragInProgress, isFalse, reason: '按下尚未开始句柄拖动');
  await gesture.moveBy(const Offset(3, 0));
  await tester.pump();
  expect(render.isHandleDragInProgress, isFalse, reason: '阈值内移动不认领拖动');
  await gesture.moveBy(const Offset(5, 0));
  await tester.pump();
  expect(render.isHandleDragInProgress, isTrue, reason: '超过六像素后开始拖动');
  return gesture;
}

bool _hitsHandle(WidgetTester tester, Finder visual) {
  var surface = tester.renderObject(visual);
  while (surface is! ElRenderView) {
    surface = surface.parent!;
  }
  return tester.hitTestOnBinding(tester.getCenter(visual)).path.any((entry) => identical(entry.target, surface));
}

RenderObject _handlePositioner(WidgetTester tester, Finder visual) {
  var node = tester.renderObject(visual);
  while (node.debugLayer is! SelectionChromeUnitLayer) {
    node = node.parent!;
  }
  return node;
}

void main() {
  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  testWidgets('默认隐藏被拖句柄，抬手恢复命中并保留扩展选区', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final render = await _selectWord(tester, controller, _platformControls());
    final handles = find.byKey(selectionHandleVisualKey);
    final before = controller.text!;
    expect(_hitsHandle(tester, handles.first), isTrue);
    expect(_hitsHandle(tester, handles.last), isTrue);
    final gesture = await _grabEndHandle(tester, render);
    expect(render.isHandleDragInProgress, isTrue, reason: '隐藏被拖句柄的一帧不能取消拖动会话');
    expect(_hitsHandle(tester, handles.first), isTrue);
    expect(_hitsHandle(tester, handles.last), isFalse);

    for (var step = 0; step < 3; step++) {
      await gesture.moveBy(Offset(45, 0));
      await tester.pump(Duration(milliseconds: 16));
      expect(render.isHandleDragInProgress, isTrue);
    }
    expect(controller.text!.length, greaterThan(before.length), reason: '通过真实句柄事件扩展选区');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(render.isHandleDragInProgress, isFalse);
    expect(render.isSelectionDragging, isFalse);
    expect(controller.text!.length, greaterThan(before.length));
    expect(_hitsHandle(tester, handles.first), isTrue);
    expect(_hitsHandle(tester, handles.last), isTrue);
    expect(tester.takeException(), isNull);
  }, variant: _mobilePlatforms);

  testWidgets('取消拖动恢复句柄命中，选区宿主卸载清理指针路由', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final render = await _selectWord(tester, controller, _platformControls());
    final handles = find.byKey(selectionHandleVisualKey);
    final canceled = await _grabEndHandle(tester, render);
    expect(render.isHandleDragInProgress, isTrue);
    await canceled.moveBy(Offset(45, 0));
    await tester.pump(Duration(milliseconds: 16));
    expect(_hitsHandle(tester, handles.last), isFalse);
    await canceled.cancel();
    await tester.pumpAndSettle();
    expect(render.isHandleDragInProgress, isFalse);
    expect(render.isSelectionDragging, isFalse);
    expect(_hitsHandle(tester, handles.first), isTrue);
    expect(_hitsHandle(tester, handles.last), isTrue);

    final detached = await _grabEndHandle(tester, render);
    expect(render.isHandleDragInProgress, isTrue);
    await tester.pumpWidget(ElTestApp(home: SizedBox.shrink()));
    expect((render.isHandleDragInProgress || render.isSelectionDragging), isFalse);
    await detached.moveBy(Offset(40, 0));
    await detached.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  }, variant: _mobilePlatforms);

  testWidgets('同一文档句柄越过另一端再折返，松手时保留最终方向', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final render = await _selectWord(tester, controller, _platformControls(), middleWord: true);
    final handles = find.byKey(selectionHandleVisualKey);
    final fixed = tester.element(handles.first);
    final moving = tester.element(handles.last);
    final fixedPositioner = _handlePositioner(tester, handles.first);
    final movingPositioner = _handlePositioner(tester, handles.last);
    final initial = render.endpoints!;
    final anchorX = initial.start.globalBottom.dx;
    final finger = tester.getCenter(handles.last);
    final gesture = await tester.startGesture(finger);
    addTearDown(gesture.removePointer);

    Future<void> moveToTextX(double x) async {
      await gesture.moveTo(finger + Offset(x - initial.end.globalBottom.dx, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }

    void expectOnlyFixedVisible({required bool swapped}) {
      final fixedVisual = swapped ? handles.last : handles.first;
      final movingVisual = swapped ? handles.first : handles.last;
      expect(tester.element(fixedVisual), same(fixed));
      expect(tester.element(movingVisual), same(moving));
      expect(_hitsHandle(tester, fixedVisual), isTrue);
      expect(_hitsHandle(tester, movingVisual), isFalse);
      expect(fixedPositioner, paints..rect(), reason: '固定端保持绘制测试句柄');
      expect(movingPositioner, paintsNothing, reason: '当前拖动端跨侧后仍隐藏');
    }

    await moveToTextX(anchorX);
    expect(controller.text, 'b', reason: '端点重合时保留原侧的一个字符');
    expect(render.dragInfoListenable.value?.side, SelectionHandleSide.end);
    expectOnlyFixedVisible(swapped: false);

    await moveToTextX(anchorX - 55);
    expect(render.isHandleDragInProgress, isTrue);
    expect(render.dragInfoListenable.value?.side, SelectionHandleSide.start);
    expect(render.endpoints!.start.globalBottom.dx, lessThan(anchorX));
    expect(render.endpoints!.end.globalBottom.dx, anchorX);
    expectOnlyFixedVisible(swapped: true);
    await tester.pump(const Duration(milliseconds: 75));
    expectOnlyFixedVisible(swapped: true);

    await moveToTextX(anchorX + 100);
    expect(render.dragInfoListenable.value?.side, SelectionHandleSide.end);
    expect(render.endpoints!.start.globalBottom.dx, anchorX);
    expect(render.endpoints!.end.globalBottom.dx, greaterThan(anchorX));
    expectOnlyFixedVisible(swapped: false);
    await tester.pump(const Duration(milliseconds: 75));
    expectOnlyFixedVisible(swapped: false);

    // 等到旧位置足以被判为稳定，再验证立即松手也不会跨侧回滚。
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 360)));
    await moveToTextX(anchorX - 55);
    final selected = controller.text;
    expect(selected, isNotEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(render.isHandleDragInProgress, isFalse);
    expect(controller.text, selected);
    expect(tester.element(handles.first), same(moving));
    expect(tester.element(handles.last), same(fixed));
    expect(_hitsHandle(tester, handles.first), isTrue);
    expect(_hitsHandle(tester, handles.last), isTrue);
    expect(movingPositioner, paints..rect());
    expect(fixedPositioner, paints..rect());
    expect(tester.takeException(), isNull);
  }, variant: _mobilePlatforms);
}
