import 'package:base_ui/base_ui.dart' show ElScroll, ElSelectionController, ElDocsSelection, ElView;

import '../support/selection.dart' show withSelectionInteraction;

import 'package:base_ui/src/cores/selection/docs/index.dart' show RenderSelectionView;
// ElDocsSelection.enabled 开关 + eager 淘汰后的选区会话清理集成验证。

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/selection/core/core.dart';

import '../support/el_test_app.dart';

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

RenderSelectionView _selectionRender(WidgetTester tester) {
  return tester.allRenderObjects.whereType<RenderSelectionView>().first;
}

void main() {
  group('ElDocsSelection.enabled', () {
    testWidgets('enabled=false: touch long press does NOT enter selection', (tester) async {
      final hapticCalls = <Object?>[];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') hapticCalls.add(call.arguments);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

      final controller = ElSelectionController();
      const textKey = Key('disabled-selection-touch-target');

      await tester.pumpWidget(
        _app(
          ElDocsSelection(
            enabled: false,
            controller: controller,
            child: const ElView(child: 'alpha beta gamma', key: textKey),
          ),
        ),
      );

      final center = tester.getCenter(find.byKey(textKey));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      addTearDown(gesture.removePointer);

      await gesture.down(center);
      await tester.pump(const Duration(milliseconds: 600));

      expect(controller.text, isNull, reason: 'disabled selection root ignores long press');
      expect(hapticCalls, isEmpty, reason: 'no haptic if long press did not fire');
      expect(_selectionRender(tester).isSelectionDragging, isFalse);
      expect(_selectionRender(tester).selectionEnabled, isFalse);

      await gesture.up();
      await tester.pump();
    });
  });

  group('selection integrates with eager membership cleanup', () {
    testWidgets('滚动先认领会取消长按候选并释放 Selection 自有 pointer 状态', (tester) async {
      // touch 拖出后滚动先认领，Selection 随即失去该 pointer 的事件资格；事件层
      // 必须同步取消它的 longPress 候选并让 Selection 释放自有会话状态，不能依赖
      // loser 继续收到 raw move/up 收尾。第二轮静止长按用来证明状态没有卡死。
      final hapticCalls = <Object?>[];
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') hapticCalls.add(call.arguments);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

      final controller = ElSelectionController();
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);
      const firstRowKey = Key('scroll-vs-selection-row-0');

      // 足够多的行保证可滚动。
      final rows = List<Widget>.generate(30, (index) {
        return SizedBox(
          height: 36,
          child: Align(
            alignment: Alignment.centerLeft,
            child: ElView(child: 'row $index text', key: index == 0 ? firstRowKey : ValueKey('row-$index')),
          ),
        );
      });

      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 240,
            height: 120,
            child: withSelectionInteraction(
              const ElSelectionBehavior(
                longPressHaptics: true,
                showHandles: false,
                showMagnifier: false,
                showToolbar: false,
              ),
              ElDocsSelection(
                controller: controller,
                child: ElScroll(controller: scrollController, physics: ClampingScrollPhysics(), children: rows),
              ),
            ),
          ),
        ),
      );

      final rowCenter = tester.getCenter(find.byKey(firstRowKey));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      addTearDown(gesture.removePointer);

      // 第一轮：滚动先胜出，等待超过长按延时也不得建立选区。
      await gesture.down(rowCenter);
      await gesture.moveBy(Offset(0, -(kTouchSlop + 12)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(controller.text, isNull, reason: 'longPress must not enter selection after drag-threshold exceeded');
      expect(hapticCalls, isEmpty, reason: 'no haptic implies no selection entered');
      expect(_selectionRender(tester).isSelectionDragging, isFalse);

      await gesture.up();
      await tester.pump();

      // 第二轮：同一 Selection 能重新接住静止长按，证明 loser 清理没有遗留
      // `_activePointer` / waitingLongPress 状态。
      final next = await tester.createGesture(kind: PointerDeviceKind.touch);
      addTearDown(next.removePointer);
      await next.down(rowCenter);
      await tester.pump(const Duration(milliseconds: 450));
      expect(controller.text, isNotNull);
      expect(_selectionRender(tester).isSelectionDragging, isTrue);
      expect(hapticCalls, hasLength(1));
      await next.up();
      await tester.pump();
    });
  });
}
