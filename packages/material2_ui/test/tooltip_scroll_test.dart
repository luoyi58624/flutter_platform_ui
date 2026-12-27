import 'package:core_widgets/base_widgets.dart' show PopupBubble;
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show Align, Scrollable, ScrollableState, Semantics;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material2_ui/src/core.dart';

import 'support/host.dart';

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.windows);
  final text = ['共享前请检查', for (var i = 0; i < 18; i++) '📁 文件 $i：仅团队可见。', '关闭共享后旧链接失效。'].join('\n');
  final body = find.byWidgetPredicate((w) => w is Div && w.child == text);
  final scroll = find.ancestor(of: body, matching: find.byType(flutter.Scrollable)).first;
  ScrollPosition position(WidgetTester t) => t.state<flutter.ScrollableState>(scroll).position;

  void viewport(WidgetTester t) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(280, 390);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('手动长提示在 RTL 和键盘遮挡下滚到末尾，箭头不移动，Tab 不进入提示', (t) async {
    viewport(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 100);
    final tip = GlobalKey<PopupState>();
    final before = FocusNode(), after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    await t.pumpWidget(
      M2TestHost.build(
        Column(
          mainAxisSize: .min,
          children: [
            M2Tooltip(
              message: text,
              popupKey: tip,
              triggers: const {},
              arrow: true,
              child: M2Button(child: '说明', focusNode: before, onTap: (_) {}),
            ),
            M2Button(child: '继续', focusNode: after, onTap: (_) {}),
          ],
        ),
        direction: .rtl,
      ),
    );
    before.requestFocus();
    tip.currentState!.open();
    await t.pumpAndSettle();
    final geometry = tip.currentState!.geometry!;
    final panel = geometry.panelRect;
    expect(panel.bottom, geometry.anchorRect.top - 8);
    expect(panel.top, 8);
    expect(panel.right, lessThanOrEqualTo(272));
    expect(before.hasPrimaryFocus, isTrue);
    final tooltip = find.byWidgetPredicate((w) => w is flutter.Semantics && w.properties.tooltip == text);
    expect(tooltip, findsOneWidget);
    expect(Directionality.of(t.element(body)), TextDirection.rtl);
    expect(position(t).maxScrollExtent, greaterThan(0));
    await t.sendEventToBinding(PointerScrollEvent(position: panel.center, scrollDelta: const Offset(0, 4000)));
    await t.pumpAndSettle();
    expect(position(t).extentAfter, closeTo(0, .01));
    expect(t.getBottomLeft(body).dy, lessThanOrEqualTo(panel.bottom));
    expect(tip.currentState!.geometry, geometry);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(after.hasPrimaryFocus, isTrue);
    await t.pump(const Duration(seconds: 5));
    expect(tip.currentState!.isOpen, isTrue);
    tip.currentState!.close();
    await t.pumpAndSettle();
    expect(body, findsNothing);
  }, variant: desktop);

  testWidgets('长按后的正文可独立拖读，按住不会超时，松开重新计时且父滚动区不漂移', (t) async {
    viewport(t);
    final tip = GlobalKey<PopupState>();
    final outer = ScrollController();
    addTearDown(outer.dispose);
    await t.pumpWidget(
      M2TestHost.build(
        Scroll.single(
          controller: outer,
          child: Column(
            children: [
              const SizedBox(height: 160),
              M2Tooltip(
                message: text,
                popupKey: tip,
                arrow: true,
                triggers: const {.longPress},
                child: M2Button(child: '说明', onTap: (_) => fail('长按不能激活按钮')),
              ),
              const SizedBox(height: 780),
            ],
          ),
        ),
      ),
    );
    await t.longPress(find.byType(M2Button));
    await t.pumpAndSettle();
    final panel = tip.currentState!.geometry!.panelRect;
    await t.pump(const Duration(seconds: 2));
    final finger = await t.startGesture(panel.center);
    await finger.moveBy(const Offset(0, -30));
    await t.pump();
    await finger.moveBy(const Offset(0, -40));
    await t.pump(const Duration(seconds: 3));
    expect(tip.currentState!.isOpen, isTrue);
    expect(position(t).pixels, greaterThan(0));
    expect(outer.offset, 0);
    await finger.up();
    await t.pump(const Duration(milliseconds: 2999));
    expect(tip.currentState!.isOpen, isTrue);
    await t.pump(const Duration(milliseconds: 1));
    expect(tip.currentState!.isOpen, isFalse);
    await t.pumpAndSettle();
    expect(body, findsNothing);
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('侧向悬停提示保留锚点，移入正文滚动后仍按离开延迟关闭', (t) async {
    viewport(t);
    final tip = GlobalKey<PopupState>();
    await t.pumpWidget(
      M2TestHost.build(
        flutter.Align(
          alignment: Alignment.centerLeft,
          child: M2Tooltip(
            message: text,
            arrow: true,
            popupKey: tip,
            placement: .right,
            child: M2IconButton(icon: Icons.share, onTap: (_) {}),
          ),
        ),
      ),
    );
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(t.getCenter(find.byType(M2IconButton)));
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    final geometry = tip.currentState!.geometry!;
    expect(geometry.panelRect.left, geometry.anchorRect.right + 8);
    expect(geometry.panelRect.right, lessThanOrEqualTo(272));
    await mouse.moveTo(geometry.panelRect.center);
    await t.sendEventToBinding(
      PointerScrollEvent(position: geometry.panelRect.center, scrollDelta: const Offset(0, 135)),
    );
    await t.pumpAndSettle();
    expect(position(t).pixels, greaterThan(0));
    await mouse.moveTo(Offset.zero);
    await t.pump(const Duration(milliseconds: 99));
    expect(tip.currentState!.isOpen, isTrue);
    await t.pump(const Duration(milliseconds: 1));
    await t.pumpAndSettle();
    expect(find.byType(PopupBubble), findsNothing);
  }, variant: desktop);

  testWidgets('换行短文保持单文本布局，窗口缩小才挂滚动，恢复后不保留多余视口', (t) async {
    viewport(t);
    t.view.physicalSize = const Size(460, 640);
    final tip = GlobalKey<PopupState>();
    const summary = '📁 仅自己可见\n团队共享\n链接权限';
    await t.pumpWidget(
      M2TestHost.build(
        M2Tooltip(message: summary, popupKey: tip, transition: null, child: const SizedBox.square(dimension: 48)),
      ),
    );
    tip.currentState!.open();
    await t.pumpAndSettle();
    final first = tip.currentState!.geometry!.panelRect;
    expect(find.byType(Scroll), findsNothing);
    expect(first.height, greaterThanOrEqualTo(102));
    t.view.physicalSize = const Size(240, 220);
    await t.pumpAndSettle();
    expect(find.byType(Scroll), findsOneWidget);
    t.view.physicalSize = const Size(460, 640);
    await t.pumpAndSettle();
    expect(find.byType(Scroll), findsNothing);
    expect(tip.currentState!.geometry!.panelRect, first);
  }, variant: desktop);
}
