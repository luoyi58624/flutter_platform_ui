import 'package:flutter/gestures.dart';

import '../support/selection.dart' show withSelectionInteraction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/view_test_api.dart';
import '../support/el_test_app.dart';

const _scrollTextKey = ValueKey<String>('decouple-scroll-text');

void _setAndroid() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
  addTearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
}

Future<void> _longPress(WidgetTester tester, Finder target) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
  addTearDown(gesture.removePointer);
  await gesture.down(tester.getTopLeft(target) + const Offset(16, 8));
  await tester.pump(const Duration(milliseconds: 10));
  await tester.pump();
  await gesture.up();
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('无旧浮层宿主：滚动视口外的句柄可真实拖动并扩缩选区', (tester) async {
    _setAndroid();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final selection = ElSelectionController();
    addTearDown(selection.dispose);
    final scrollKey = ValueKey('decouple-scroll');

    await tester.pumpWidget(
      ElTestApp(
        home: Directionality(
          textDirection: .ltr,
          child: Align(
            alignment: .topLeft,
            child: SizedBox(
              width: 320,
              height: 200,
              child: SelectionChromeSlotHost(
                child: Column(
                  children: [
                    SizedBox(
                      key: scrollKey,
                      height: 16,
                      child: ElScroll(
                        controller: controller,
                        children: [
                          withSelectionInteraction(
                            ElSelectionBehavior(
                              longPressDelay: Duration(milliseconds: 10),
                              longPressSelection: .paragraph,
                              showMagnifier: false,
                              showToolbar: false,
                              // 单独验证溢出命中，避免视口外的手指触发边缘自滚。
                              touchAutoScroll: ElSelectionAutoScrollConfig(
                                beltExtent: 0,
                                speedRampExtent: 150,
                                maxFrameDelta: 0,
                              ),
                              showHandles: true,
                              longPressHaptics: true,
                              hideHandlesWhileScrolling: true,
                              hideDraggedHandle: true,
                              hideHandleBehindMagnifier: true,
                            ),
                            ElDocsSelection(
                              controller: selection,
                              child: ElView(
                                key: _scrollTextKey,
                                style: ElStyle(width: 260, height: 16, fontSize: 12, lineHeight: 1.5),
                                child: 'alpha beta gamma',
                              ),
                            ),
                          ),
                          ElView(style: ElStyle(height: 900)),
                        ],
                      ),
                    ),
                    Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _longPress(tester, find.byKey(_scrollTextKey));
    expect(find.byKey(selectionHandleVisualKey), findsWidgets);

    final handle = find.byKey(selectionHandleVisualKey).last;
    expect(
      find.ancestor(of: handle, matching: find.byType(SelectionChromeSlotHost)),
      findsOneWidget,
      reason: 'chrome 必须挂在页面 slot 层',
    );
    expect(
      find.ancestor(of: handle, matching: find.byType(ElScroll)),
      findsNothing,
      reason: 'chrome 不得落在滚动容器内部（会被裁剪）',
    );
    final handleRect = tester.getRect(handle);
    expect(handleRect.center.dy, greaterThan(tester.getRect(find.byKey(scrollKey)).bottom));
    final before = selection.text!;
    RenderObject? selectionRender = tester.renderObject(find.byKey(_scrollTextKey));
    while (selectionRender is! RenderSelectionView) {
      selectionRender = selectionRender!.parent;
    }
    final render = selectionRender;
    final drag = await tester.startGesture(handleRect.center, kind: .touch);
    addTearDown(drag.removePointer);
    await tester.pump();
    expect(render.isHandleDragInProgress, isFalse, reason: '按下只隔离正文，尚未超过拖动阈值');
    await drag.moveBy(const Offset(-3, 0));
    await tester.pump();
    expect(render.isHandleDragInProgress, isFalse, reason: '阈值内的小幅移动不能启动拖动');
    expect(selection.text, before, reason: '尚未认领时保留原选区');
    await drag.moveBy(const Offset(-5, 0));
    await tester.pump();
    expect(render.isHandleDragInProgress, isTrue, reason: '滚动裁剪以外的句柄仍可认领触摸');
    await drag.moveBy(Offset(-88, 0));
    await tester.pump(Duration(milliseconds: 16));
    expect(selection.text!.length, lessThan(before.length), reason: '真实句柄移动必须改变选区');
    await drag.up();
    await tester.pump();
    expect((render.isHandleDragInProgress || render.isSelectionDragging), isFalse);
    expect(controller.offset, 0);
  });

  testWidgets('提升后的句柄响应 controls 动态更新，选区内容保持', (tester) async {
    _setAndroid();
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    var showHandles = true;
    late StateSetter update;
    await tester.pumpWidget(
      ElTestApp(
        home: SelectionChromeSlotHost(
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Align(
                alignment: .topLeft,
                child: withSelectionInteraction(
                  ElSelectionBehavior(
                    longPressDelay: Duration(milliseconds: 10),
                    longPressSelection: .paragraph,
                    showHandles: showHandles,
                    showMagnifier: false,
                    showToolbar: false,
                    longPressHaptics: true,
                    hideHandlesWhileScrolling: true,
                    hideDraggedHandle: true,
                    hideHandleBehindMagnifier: true,
                  ),
                  ElDocsSelection(
                    controller: controller,
                    child: ElView(
                      key: _scrollTextKey,
                      style: ElStyle(width: 260, height: 40, fontSize: 12),
                      child: 'alpha beta gamma',
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await _longPress(tester, find.byKey(_scrollTextKey));
    final selected = controller.text;
    expect(selected, isNotEmpty);
    expect(find.byKey(selectionHandleVisualKey), findsNWidgets(2));

    update(() => showHandles = false);
    await tester.pumpAndSettle();
    expect(find.byKey(selectionHandleVisualKey), findsNothing);
    expect(controller.text, selected);

    update(() => showHandles = true);
    await tester.pumpAndSettle();
    expect(find.byKey(selectionHandleVisualKey), findsNWidgets(2));
    expect(controller.text, selected);
    expect(tester.takeException(), isNull);
  });
}
