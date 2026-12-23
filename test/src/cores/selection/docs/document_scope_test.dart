import 'package:base_ui/base_ui.dart'
    show ElImageView, ElScroll, ElSelectionController, ElDocsSelection, ElStyle, ElView;

import '../support/selection.dart' show withSelectionInteraction;

import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/selection/core/core.dart';
import 'package:base_ui/src/cores/selection/docs/index.dart' show RenderSelectionView;

import '../support/el_test_app.dart';

Widget _host(Widget child) => ElTestApp(
  home: Align(
    alignment: .topLeft,
    child: SizedBox(width: 360, height: 240, child: child),
  ),
);

Widget _line(String text, {Key? key}) => ElView(
  key: key,
  style: ElStyle(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
  child: text,
);

void main() {
  testWidgets('嵌套根并入外层文档，禁用内根不把内容移交外根', (tester) async {
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    Widget build(bool enabled) => _host(
      ElDocsSelection(
        controller: outer,
        child: Column(
          children: [
            _line('outer'),
            ElDocsSelection(controller: inner, enabled: enabled, child: _line('inner')),
          ],
        ),
      ),
    );
    await tester.pumpWidget(build(true));
    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'outer\ninner');
    expect(inner.text, 'inner');
    inner.selectAll();
    await tester.pump();
    expect(outer.text, 'inner');
    expect(inner.text, 'inner');
    await tester.pumpWidget(build(false));
    outer.selectAll();
    await tester.pump();
    expect(outer.text, 'outer');
    expect(inner.text, isNull);
  });

  testWidgets('桌面双击选词、三击选段并在抬手后保留范围', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: controller,
          child: Align(
            alignment: .topLeft,
            child: _line('first last', key: key),
          ),
        ),
      ),
    );
    final point = tester.getTopLeft(find.byKey(key)) + Offset(30, 10);
    for (var count = 0; count < 3; count++) {
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.down(point);
      await tester.pump(Duration(milliseconds: 20));
      await pointer.up();
      await tester.pump(Duration(milliseconds: 40));
      await pointer.removePointer();
      if (count == 1) expect(controller.text, 'first');
      if (count == 2) expect(controller.text, 'first last');
    }
  });

  testWidgets('触摸长按与句柄拖动共享官方范围', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        withSelectionInteraction(
          ElSelectionBehavior(
            longPressDelay: Duration.zero,
            longPressHaptics: false,
            handleHaptics: false,
            showMagnifier: false,
            showToolbar: false,
            showHandles: true,
            hideHandlesWhileScrolling: true,
            hideDraggedHandle: true,
            hideHandleBehindMagnifier: true,
          ),
          ElDocsSelection(
            controller: controller,
            child: Align(
              alignment: .topLeft,
              child: _line('first last', key: key),
            ),
          ),
        ),
      ),
    );
    final pointer = await tester.createGesture(kind: PointerDeviceKind.touch);
    await pointer.down(tester.getTopLeft(find.byKey(key)) + Offset(30, 10));
    await tester.pump();
    expect(controller.text, 'first');
    await pointer.up();
    await tester.pump();
    await pointer.removePointer();
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().toSet().single;
    final end = root.endpoints!.end.globalBottom;
    root.beginHandleDrag(SelectionHandleSide.end, end);
    root.updateHandleDrag(end + Offset(100, 0));
    await tester.pump();
    root.endHandleDrag();
    expect(controller.text, 'first last');
    expect(root.dragInfoListenable.value, isNull);
  });

  testWidgets('触摸重复选中同一词仍会显示句柄，几何不变也同步交互形态', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        withSelectionInteraction(
          ElSelectionBehavior(
            longPressDelay: Duration.zero,
            longPressHaptics: false,
            showMagnifier: false,
            showToolbar: false,
            showHandles: true,
            hideHandlesWhileScrolling: true,
            hideDraggedHandle: true,
            hideHandleBehindMagnifier: true,
          ),
          ElDocsSelection(
            controller: controller,
            child: Align(
              alignment: .topLeft,
              child: _line('word', key: key),
            ),
          ),
        ),
      ),
    );
    controller.selectAll();
    await tester.pumpAndSettle();
    expect(find.byKey(selectionHandleVisualKey), findsNothing);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.touch);
    await pointer.down(tester.getTopLeft(find.byKey(key)) + Offset(30, 10));
    await tester.pump();
    await pointer.up();
    await pointer.removePointer();
    await tester.pumpAndSettle();
    expect(controller.text, 'word');
    expect(find.byKey(selectionHandleVisualKey), findsNWidgets(2));
  });

  testWidgets('根焦点Ctrl+A/C与Escape只作用于当前文档', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    String? clipboard;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(_host(ElDocsSelection(controller: controller, child: _line('document'))));
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().toSet().single;
    root.rootFocusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(controller.text, 'document');
    expect(clipboard, 'document');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(controller.text, isNull);
  });

  testWidgets('根卸载会解绑控制器和在途句柄路由', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(ElDocsSelection(controller: controller, child: _line('document'))));
    controller.selectAll();
    await tester.pump();
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().toSet().single;
    root.beginHandleDrag(SelectionHandleSide.end, root.endpoints!.end.globalBottom, pointer: 88);
    await tester.pumpWidget(SizedBox());
    await tester.pump();
    expect(controller.text, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有替代文字的图片仍有选区，文本结果为空字符串', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: controller,
          child: ElImageView.memory(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4AWMAAQAABQABDQottAAAAABJRU5ErkJggg==',
            ),
            width: 24,
            height: 24,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.selectAll();
    await tester.pump();
    expect(controller.hasSelection, isTrue);
    expect(controller.text, '');
  });

  testWidgets('userSelect all 双击使用当前文档官方范围整选文本', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: controller,
          child: Align(
            alignment: .topLeft,
            child: ElView(
              key: key,
              style: ElStyle(fontSize: 20, fontFamily: 'Ahem', userSelect: .all),
              child: 'first last',
            ),
          ),
        ),
      ),
    );
    final point = tester.getTopLeft(find.byKey(key)) + Offset(30, 10);
    for (var count = 0; count < 2; count++) {
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.down(point);
      await tester.pump(Duration(milliseconds: 20));
      await pointer.up();
      await tester.pump(Duration(milliseconds: 40));
      await pointer.removePointer();
    }
    expect(controller.text, 'first last');
  });

  testWidgets('鼠标拖选到滚动边缘会推进视口，抬手结束自动滚动', (tester) async {
    final controller = ElSelectionController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final first = GlobalKey();
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: controller,
          child: ElScroll(
            controller: scroll,
            children: [for (var i = 0; i < 40; i++) _line('row $i', key: i == 0 ? first : null)],
          ),
        ),
      ),
    );
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.down(tester.getTopLeft(find.byKey(first)) + Offset(1, 10));
    await pointer.moveTo(Offset(80, 238));
    await tester.pump(Duration(milliseconds: 20));
    await tester.pump(Duration(milliseconds: 100));
    expect(scroll.offset, greaterThan(0));
    expect(controller.text, isNotEmpty);
    await pointer.up();
    await pointer.removePointer();
    await tester.pump();
    final offset = scroll.offset;
    await tester.pump(Duration(milliseconds: 100));
    expect(scroll.offset, offset);
  });
}
