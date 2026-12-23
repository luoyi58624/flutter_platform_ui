import 'package:base_ui/base_ui.dart'
    show ElEvent, ElSelectionController, ElDocsSelection, ElSemantics, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;

import '../support/portal.dart';
import '../support/el_test_app.dart';

/// overlay 与底层的指针 / 选区隔离（2026-08-03 裁决，封堵"弹窗展示时底层
/// 内容还能选中"事故）：
///
/// 1. 面板命中不透明：落点在面板上不得启动底层选区、不得触发底层点击/hover；
///    面板外照常穿透。
/// 3. 选区上下文隔离：面板默认不启用选择；显式根独立选择。

void main() {
  const pageTextKey = ValueKey('page-text');
  const pageText2Key = ValueKey('page-text-2');
  const panelKey = ValueKey('panel');

  Widget app({required ElSelectionController pageController, ValueChanged<Offset>? onPageTap}) {
    return ElTestApp(
      home: ElTestPortal(
        child: ElDocsSelection(
          controller: pageController,
          child: ElView(
            style: const ElStyle(width: 400, height: 300),
            event: onPageTap == null ? null : ElEvent(onTap: (e) => onPageTap(e.globalPosition)),
            // 两行文本隔开 180px：面板（topLeft 300×120）只盖第一行，
            // 第二行在面板下方可自由交互。
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ElView(
                  key: pageTextKey,
                  semantics: ElSemantics(label: 'page-selection-content'),
                  child: 'alpha bravo charlie',
                ),
                const ElView(style: ElStyle(height: 180)),
                const ElView(key: pageText2Key, child: 'delta echo foxtrot'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 覆盖底层文本的免锚面板（topLeft 全盖两行文本区域）。
  ElTestPortalState showPanel(WidgetTester tester, {Widget? content, bool captureFocus = true}) {
    final ctx = tester.element(find.byKey(pageTextKey));
    return ElTestPortal.of(ctx).show(
      align: Alignment.topLeft,
      captureFocus: captureFocus,
      builder: (c) => ElView(
        key: panelKey,
        style: const ElStyle(width: 300, height: 120, bgColor: Color(0xFFEEEEEE)),
        child: content,
      ),
    );
  }

  Future<void> mouseDrag(WidgetTester tester, Offset from, Offset to) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(from);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  }

  Future<void> pressCtrlA(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  testWidgets('面板命中不透明：面板上拖拽不启动底层选区，面板上点击不触底层 onTap', (tester) async {
    final pageController = ElSelectionController();
    addTearDown(pageController.dispose);
    final taps = <Offset>[];

    await tester.pumpWidget(app(pageController: pageController, onPageTap: taps.add));
    showPanel(tester);
    await tester.pump();
    await tester.pump();

    final panelRect = tester.getRect(find.byKey(panelKey));
    // 面板压住底层文本；在面板内横向拖拽（对应底层文本行位置）
    await mouseDrag(tester, panelRect.topLeft + const Offset(4, 8), panelRect.topLeft + const Offset(200, 8));
    expect(pageController.text, isNull, reason: '落点在面板上不得启动底层选区');

    await tester.tapAt(panelRect.center);
    await tester.pumpAndSettle();
    expect(taps, isEmpty, reason: '面板矩形内点击不穿透到底层 onTap');

    // 面板外照常穿透：点击面板下方的底层区域，onTap 正常触发
    await tester.tapAt(Offset(panelRect.left + 10, panelRect.bottom + 40));
    await tester.pumpAndSettle();
    expect(taps, hasLength(1), reason: '面板外区域照常穿透到底层');
  });

  testWidgets('选区上下文隔离：面板显式根不进底层并独立 Ctrl+A', (tester) async {
    const overlayTextKey = ValueKey('overlay-text');
    final pageController = ElSelectionController();
    final overlayController = ElSelectionController();
    addTearDown(pageController.dispose);
    addTearDown(overlayController.dispose);

    await tester.pumpWidget(app(pageController: pageController));
    showPanel(
      tester,
      // 此用例单独验证两个选区根，允许在它们之间主动换焦。
      captureFocus: false,
      content: ElDocsSelection(
        controller: overlayController,
        child: const ElView(key: overlayTextKey, child: 'overlay content'),
      ),
    );
    await tester.pump();

    // 底层 Ctrl+A：先点底层文本（面板外）授焦再全选——不含弹层文本
    final line2 = tester.getRect(find.byKey(pageText2Key));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(line2.center);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pumpAndSettle();
    await pressCtrlA(tester);
    expect(pageController.text, 'alpha bravo charlie\ndelta echo foxtrot', reason: '弹层内容不注册进底层根');

    // 弹层内 Ctrl+A：点弹层文本授焦 → 只选弹层内容，底层选区不被替换为弹层内容
    final overlayGesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await overlayGesture.down(tester.getCenter(find.byKey(overlayTextKey)));
    await tester.pump(const Duration(milliseconds: 16));
    await overlayGesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await overlayGesture.removePointer();
    await tester.pumpAndSettle();
    await pressCtrlA(tester);
    expect(overlayController.text, 'overlay content', reason: '弹层内选区上下文独立工作');
    expect(pageController.text, isNot(contains('overlay')), reason: '弹层选区不溢出到底层上下文');
  });

  testWidgets('原生模态屏蔽底层语义和交互，前景选区产生后接管范围', (tester) async {
    const modalTextKey = ValueKey('modal-selection-text');
    final semantics = tester.ensureSemantics();
    final pageController = ElSelectionController();
    final modalController = ElSelectionController();
    addTearDown(pageController.dispose);
    addTearDown(modalController.dispose);
    await tester.pumpWidget(app(pageController: pageController));

    final pageText = find.byKey(pageTextKey);
    final firstTextRender = tester.renderObject(pageText);
    final firstParticipant = selectionParticipantOf(firstTextRender)!;
    final secondParticipant = selectionParticipantOf(tester.renderObject(find.byKey(pageText2Key)))!;
    pageController.selectAll();
    await tester.pump();
    const retainedFirstRange = TextRange(start: 0, end: 19);
    const retainedSecondRange = TextRange(start: 0, end: 18);
    expect(firstParticipant.currentSelectionRange, retainedFirstRange);
    expect(secondParticipant.currentSelectionRange, retainedSecondRange);
    expect(find.semantics.byLabel('page-selection-content'), findsOne);

    final navigator = Navigator.of(tester.element(pageText));
    final modalText = find.byKey(modalTextKey);

    Future<void> openModal() async {
      navigator.push(
        RawDialogRoute<void>(
          barrierDismissible: false,
          barrierColor: const Color(0xFFEEEEEE),
          transitionDuration: Duration.zero,
          requestFocus: false,
          pageBuilder: (_, _, _) => ElDocsSelection(
            controller: modalController,
            child: ElView(
              style: const ElStyle(width: '100%', height: '100%', bgColor: Color(0xFFEEEEEE)),
              child: ElView(
                key: modalTextKey,
                semantics: ElSemantics(label: 'modal-selection-content'),
                child: 'modal selection',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('page-selection-content'), findsNothing);
      expect(find.semantics.byLabel('modal-selection-content'), findsOne);
    }

    Future<void> closeModal() async {
      navigator.pop();
      await tester.pumpAndSettle();
      expect(modalText, findsNothing);
      expect(find.semantics.byLabel('modal-selection-content'), findsNothing);
      expect(find.semantics.byLabel('page-selection-content'), findsOne);
    }

    await openModal();
    expect(modalController.hasSelection, isFalse);
    expect(firstParticipant.currentSelectionRange, retainedFirstRange);
    expect(secondParticipant.currentSelectionRange, retainedSecondRange);
    final coveredPoint = tester.getCenter(pageText);
    expect(
      tester.hitTestOnBinding(coveredPoint).path.map((entry) => entry.target),
      isNot(contains(firstTextRender)),
      reason: '模态显示期间覆盖坐标不能命中底层文本',
    );

    await closeModal();
    expect(firstParticipant.currentSelectionRange, retainedFirstRange);
    expect(secondParticipant.currentSelectionRange, retainedSecondRange);
    expect(pageController.text, 'alpha bravo charlie\ndelta echo foxtrot');

    await openModal();
    final modalRect = tester.getRect(modalText);
    final from = modalRect.centerLeft + const Offset(2, 0);
    expect(tester.getRect(pageText).contains(from), isTrue, reason: '拖选起点位于前景和底层文本的重合区域');
    await mouseDrag(tester, from, modalRect.centerRight - const Offset(2, 0));
    expect(modalController.text, 'modal selection');
    expect(firstParticipant.currentSelectionRange, isNull);
    expect(secondParticipant.currentSelectionRange, isNull);
    expect(pageController.text, isNull);

    await closeModal();
    expect(modalController.text, isNull);
    expect(pageController.text, isNull);
    final pageRect = tester.getRect(pageText);
    await mouseDrag(tester, pageRect.centerLeft + const Offset(2, 0), pageRect.centerRight - const Offset(2, 0));
    expect(firstParticipant.currentSelectionRange, retainedFirstRange);
    expect(pageController.text, 'alpha bravo charlie');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
