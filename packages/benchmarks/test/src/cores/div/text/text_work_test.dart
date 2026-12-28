import 'dart:convert';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart';

void main() {
  testWidgets('已挂载非空字符串换字保留文字通知但不重复扫描选区归属', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(TextWork.scene(key));
    final host = tester.renderObject<RenderDiv>(find.byKey(key));
    final engine = ObservedTextEngine(host);
    addTearDown(engine.dispose);
    engine.setPayload('Item - 999');
    engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
    engine.syncCalls = 0;
    final painter = engine.painterForTest;
    BenchmarkProbe.reset();
    for (var index = 1000; index < 1024; index++) {
      engine.setPayload('Item - $index');
      engine.layoutContent(BoxConstraints(maxWidth: 240), TextWork.input(host));
      expect(engine.painterForTest, same(painter));
      final content = engine.selectionContent;
      expect(content.selectionTextLength, 'Item - $index'.length);
      expect(content.selectionTextForRange(.new(start: 0, end: content.selectionTextLength)), 'Item - $index');
    }
    debugPrint('TEXT_UPDATE_WORK ${jsonEncode({'updates': 24, 'selection_ownership_syncs': engine.syncCalls})}');
    expect(engine.syncCalls, 0);
    final configurations = BenchmarkProbe.snapshot()['textPainterConfigureCount'];
    if (configurations != null) expect(configurations, 0);
  });

  group('选区覆盖形状', () {
    testWidgets('多行部分选中：N 次裁剪重绘只对应 ≤1 次 overlay shape', (tester) async {
      tester.view.physicalSize = const Size(300, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = SelectionController();
      await tester.pumpWidget(
        ElTestApp(
          home: TestFrame(
            alignment: Alignment.topLeft,
            child: TestBox(
              width: 200,
              child: DocsSelection(
                controller: controller,
                child: const Div(
                  style: Style(
                    fontSize: 14,
                    onSelection: Style(bgColor: Color(0x553b82f6), color: Color(0xffffffff)),
                  ),
                  child: 'aaa bbb ccc ddd eee fff ggg hhh iii jjj kkk lll mmm nnn ooo ppp qqq rrr sss ttt',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final render = tester.renderObject<RenderDiv>(find.byType(Div).first);
      final size = render.size;

      // 鼠标拖选：从第一行中段拖到倒数第二行中段 —— 部分选中（非全选），跨多行，
      // 于是走逐 rect clip 分支。
      final start = render.localToGlobal(Offset(size.width * 0.4, 8));
      final end = render.localToGlobal(Offset(size.width * 0.6, size.height - 12));
      final mouse = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await mouse.moveTo(end);
      await tester.pump();
      await mouse.up();
      await tester.pump();

      final sel = controller.text;
      expect(sel, isNotNull, reason: '拖选后必须有选区');

      // 计一帧：重绘时逐 rect 裁剪的次数 vs overlay 真 shape 次数。
      final clipBefore = (TextWork.engineOf(render)?.debugSelectionClipRectOverlayCount ?? 0);
      BenchmarkProbe.reset();
      render.markNeedsPaint();
      await tester.pump();
      final clips = (TextWork.engineOf(render)?.debugSelectionClipRectOverlayCount ?? 0) - clipBefore;
      final shapes = BenchmarkProbe.selectionOverlayLayoutCount;

      // ignore: avoid_print
      print('[选中 overlay] 本帧裁剪重绘=$clips  overlay shape=$shapes');
      expect(clips, 1, reason: '部分选中走并集 path 一次裁剪重绘（不再是逐行 N 次）');
      expect(shapes, lessThanOrEqualTo(1), reason: 'overlay 与 rect 无关：裁剪重绘只该 shape ≤1 次');

      controller.clear();
      await tester.pump();
    });
  });
}
