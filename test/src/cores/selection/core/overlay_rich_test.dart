import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/div/style/internal/benchmark_probe.dart';

import '../../div/support/view_test_api.dart';
import '../support/el_test_app.dart';

// 只检查 TextSpan 选区的覆盖层缓存，不以无头测试推断设备帧耗时。

final _text = '重复采样文本用于撑大富文本段落，' * 100;
const _key = ValueKey('native-span-selection');

Future<ElRenderView> _pumpRich(WidgetTester tester, ElSelectionController controller, Color color) async {
  await tester.pumpWidget(
    ElTestApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: ElDocsSelection(
          controller: controller,
          child: ElView(
            key: _key,
            style: ElStyle(fontSize: 14, lineHeight: 1.5, onSelection: ElStyle(color: Color(0xFFFFFFFF))),
            child: TextSpan(
              children: [
                TextSpan(
                  text: '关键词',
                  style: TextStyle(color: color),
                ),
                TextSpan(text: '\n$_text\n$_text'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return tester.renderObject<ElRenderView>(find.byKey(_key));
}

void main() {
  setUp(() => BenchmarkProbe.reset());

  testWidgets('TextSpan 连续拖选只构建一次覆盖层排版', semanticsEnabled: false, (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await _pumpRich(tester, controller, Color(0xFF2196F3));
    final gesture = await tester.startGesture(Offset(30, 40), kind: PointerDeviceKind.mouse);
    await tester.pump();
    for (var move = 1; move <= 20; move++) {
      await gesture.moveTo(Offset.lerp(Offset(30, 40), Offset(600, 400), move / 20)!);
      await tester.pump();
    }
    await gesture.up();
    expect(controller.text, isNotNull);
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 1);
  });

  testWidgets('TextSpan 样式更新后只重建一次覆盖层，后续重绘复用缓存', semanticsEnabled: false, (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final render = await _pumpRich(tester, controller, Color(0xFF2196F3));
    controller.selectAll();
    await tester.pump();
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 1);
    BenchmarkProbe.reset();
    await _pumpRich(tester, controller, Color(0xFFF44336));
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 1);
    final layouts = render.debugLayoutCount;
    for (var frame = 0; frame < 5; frame++) {
      render.markNeedsPaint();
      await tester.pump();
    }
    expect(controller.text, isNotNull);
    expect(render.debugLayoutCount, layouts);
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 1);
  });

  testWidgets('选区内的祖先更新文字色后重绘已选中的后代', semanticsEnabled: false, (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    const text = RepaintBoundary(child: ElView(child: 'selectable text'));
    Future<void> pump(Color foreground) => tester.pumpWidget(
      ElTestApp(
        home: ElDocsSelection(
          controller: controller,
          child: ElView(
            style: ElStyle(onSelection: ElStyle(color: foreground)),
            child: text,
          ),
        ),
      ),
    );

    await pump(Color(0xFFFFFFFF));
    controller.selectAll();
    await tester.pump();
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 1);
    await pump(Color(0xFFFFEB3B));
    expect(BenchmarkProbe.selectionOverlayLayoutCount, 2);
  });
}
