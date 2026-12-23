import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;
// selection 伪类 per-participant 着色接线（Phase 2a）：
//
// - 文本宿主：声明节点用自己的色，未声明邻段回退 root 默认 → 混排双色
// - vars 通道：selection.bgColor 引用 '--key' 经宿主 vars 表折算
// - 状态流入：hovered 嵌套 selection 随真实 hover 激活/退场
// - 图片宿主：Image.style.onSelection.bgColor 生效

import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/image/render/image.dart';

import '../support/el_test_app.dart';

// 1×1 透明 png（与 selection_test.dart 同款字节）。

final Uint8List _transparentPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, //
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, //
  0x42, 0x60, 0x82,
]);

Widget _app(Widget child, {Style? selection}) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: Style(alignment: Alignment.topLeft, onSelection: selection),
        child: child,
      ),
    ),
  );
}

const _styledKey = Key('styled-text');
const _plainKey = Key('plain-text');

Future<void> _dragSelectAll(WidgetTester tester, Rect from, Rect to) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(gesture.removePointer);
  await gesture.down(from.centerLeft + const Offset(1, 0));
  await gesture.moveTo(to.centerRight - const Offset(1, 0));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

void main() {
  testWidgets('声明节点用自己的 selection 色，未声明邻段回退 root（混排双色）', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(
      _app(
        DocsSelection(
          controller: controller,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Div(
                key: _styledKey,
                child: 'styled segment',
                style: Style(
                  onSelection: Style(bgColor: Color(0xFF123456), color: Color(0xFFFEDCBA)),
                ),
              ),
              Div(key: _plainKey, child: 'plain segment'),
            ],
          ),
        ),
      ),
    );

    await _dragSelectAll(tester, tester.getRect(find.byKey(_styledKey)), tester.getRect(find.byKey(_plainKey)));
    expect(controller.text, 'styled segment\nplain segment');

    final styled = tester.renderObject<RenderDiv>(find.byKey(_styledKey));
    final plain = tester.renderObject<RenderDiv>(find.byKey(_plainKey));
    expect(selectionParticipantOf(styled)!.effectiveSelectionBgColor, const Color(0xFF123456));
    expect(selectionParticipantOf(styled)!.effectiveSelectionTextColor, const Color(0xFFFEDCBA));
    // 未声明邻段回退 root 兜底（与声明节点不同色 = 混排双色语义）。
    expect(selectionParticipantOf(plain)!.effectiveSelectionBgColor, isNot(const Color(0xFF123456)));
    expect(
      selectionParticipantOf(plain)!.effectiveSelectionBgColor,
      selectionParticipantOf(styled)!.selectionColor,
      reason: '回退值即 root 推送色',
    );
  });

  for (final foreground in const [null, Color(0xFFFFFFFF)]) {
    final behavior = foreground == null ? '保留原字色' : '继承祖先的选区字色';
    testWidgets('onSelection 只声明 bgColor 时$behavior', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          DocsSelection(
            controller: controller,
            child: const Div(
              key: _styledKey,
              child: 'only bg',
              style: Style(onSelection: Style(bgColor: Color(0xFF123456))),
            ),
          ),
          selection: foreground == null ? null : Style(bgColor: const Color(0xFF3367D1), color: foreground),
        ),
      );

      final rect = tester.getRect(find.byKey(_styledKey));
      await _dragSelectAll(tester, rect, rect);
      final styled = tester.renderObject<RenderDiv>(find.byKey(_styledKey));
      final participant = selectionParticipantOf(styled)!;
      expect(participant.selectionColor, foreground == null ? const Color(0x553B82F6) : const Color(0xFF3367D1));
      expect(participant.selectionTextColor, foreground);
      expect(participant.effectiveSelectionBgColor, const Color(0xFF123456));
      expect(participant.effectiveSelectionTextColor, foreground);
    }, variant: const TargetPlatformVariant({TargetPlatform.windows}));
  }

  testWidgets('hovered 嵌套 selection：hover 激活换色，移出恢复', (tester) async {
    final controller = SelectionController();
    await tester.pumpWidget(
      _app(
        DocsSelection(
          controller: controller,
          child: const Div(
            key: _styledKey,
            child: 'hover nested',
            style: Style(
              onSelection: Style(bgColor: Color(0xFF111111)),
              onHover: Style(onSelection: Style(bgColor: Color(0xFF999999))),
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(_styledKey));
    // 拖选后立即移除指针：抬起的鼠标指针仍停留原地悬停，会叠加干扰 hover 断言。
    final drag = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await drag.down(rect.centerLeft + const Offset(1, 0));
    await drag.moveTo(rect.centerRight - const Offset(1, 0));
    await tester.pump();
    await drag.up();
    await drag.removePointer();
    await tester.pump();
    final styled = tester.renderObject<RenderDiv>(find.byKey(_styledKey));
    expect(selectionParticipantOf(styled)!.effectiveSelectionBgColor, const Color(0xFF111111));

    final hover = await tester.createGesture(kind: PointerDeviceKind.mouse, pointer: 9);
    addTearDown(hover.removePointer);
    await hover.addPointer(location: rect.center);
    await tester.pump();
    expect(
      selectionParticipantOf(styled)!.effectiveSelectionBgColor,
      const Color(0xFF999999),
      reason: 'hover 位流入 extract',
    );

    await hover.moveTo(rect.bottomRight + const Offset(100, 100));
    await tester.pump();
    expect(
      selectionParticipantOf(styled)!.effectiveSelectionBgColor,
      const Color(0xFF111111),
      reason: '退出 hover 恢复 base 声明',
    );
  });

  testWidgets('Image.style.onSelection.bgColor 生效', (tester) async {
    final controller = SelectionController();
    const imageKey = Key('sel-image');
    await tester.pumpWidget(
      _app(
        DocsSelection(
          controller: controller,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Div(key: _plainKey, child: 'before image'),
              Image.memory(
                _transparentPng,
                key: imageKey,
                src: 'https://example.test/image.png',
                alt: 'diagram',
                width: 40,
                height: 24,
                style: const Style(onSelection: Style(bgColor: Color(0x55336699))),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await _dragSelectAll(tester, tester.getRect(find.byKey(_plainKey)), tester.getRect(find.byKey(imageKey)));

    final image = tester.renderObject<ElRenderImage>(find.byKey(imageKey));
    expect(image.currentSelectionRange, isNotNull, reason: '图片被扫进选区');
    expect(selectionParticipantOf(image)!.effectiveSelectionBgColor, const Color(0x55336699));
  });
}
