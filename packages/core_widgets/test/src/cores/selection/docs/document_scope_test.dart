import 'dart:convert';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';

Widget _host(Widget child) => ElTestApp(
  home: Div(
    style: Style(alignment: .topLeft),
    child: Div(style: Style(width: 360, height: 240), child: child),
  ),
);

Widget _line(String text, {Key? key}) => Div(
  key: key,
  style: Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
  child: text,
);

void main() {
  testWidgets('嵌套根并入外层文档，禁用内根不把内容移交外根', (tester) async {
    final outer = SelectionController();
    final inner = SelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    Widget build(bool enabled) => _host(
      DocsSelection(
        controller: outer,
        child: Column(
          children: [
            _line('outer'),
            DocsSelection(controller: inner, enabled: enabled, child: _line('inner')),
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

  testWidgets('桌面第二次按下即选词、第三次按下即选段并在抬手后保留范围', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: controller,
          child: Div(
            style: Style(alignment: .topLeft),
            child: _line('first last', key: key),
          ),
        ),
      ),
    );
    final point = tester.getTopLeft(find.byKey(key)) + Offset(30, 10);
    for (var count = 0; count < 3; count++) {
      final pointer = await tester.createGesture(kind: .mouse);
      await pointer.down(point);
      if (count == 1) expect(controller.text, 'first');
      if (count == 2) expect(controller.text, 'first last');
      await tester.pump(const .new(milliseconds: 20));
      await pointer.up();
      await tester.pump(const .new(milliseconds: 40));
      await pointer.removePointer();
      if (count == 1) expect(controller.text, 'first');
      if (count == 2) expect(controller.text, 'first last');
    }
  });

  testWidgets('触摸长按与句柄拖动共享官方范围', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        DocsSelection(
          longPressDelay: Duration.zero,
          longPressHaptics: false,
          handleHaptics: false,
          showToolbar: false,
          showHandles: true,
          hideHandlesWhileScrolling: true,
          hideDraggedHandle: true,
          hideHandleBehindMagnifier: true,

          controller: controller,
          child: Div(
            style: Style(alignment: .topLeft),
            child: _line('first last', key: key),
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
    final end = root.session.endpointsListenable.value!.end.globalBottom;
    root.session.beginHandleDrag(SelectionHandleSide.end, end);
    root.session.updateHandleDrag(end + Offset(100, 0));
    await tester.pump();
    root.session.endHandleDrag();
    expect(controller.text, 'first last');
    expect(root.session.dragInfoListenable.value, isNull);
  });

  testWidgets('触摸重复选中同一词仍会显示句柄，几何不变也同步交互形态', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        DocsSelection(
          longPressDelay: Duration.zero,
          longPressHaptics: false,
          showToolbar: false,
          showHandles: true,
          hideHandlesWhileScrolling: true,
          hideDraggedHandle: true,
          hideHandleBehindMagnifier: true,

          controller: controller,
          child: Div(
            style: Style(alignment: .topLeft),
            child: _line('word', key: key),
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
    final controller = SelectionController();
    addTearDown(controller.dispose);
    String? clipboard;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(_host(DocsSelection(controller: controller, child: _line('document'))));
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
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(DocsSelection(controller: controller, child: _line('document'))));
    controller.selectAll();
    await tester.pump();
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().toSet().single;
    root.session.beginHandleDrag(
      SelectionHandleSide.end,
      root.session.endpointsListenable.value!.end.globalBottom,
      pointer: 88,
    );
    await tester.pumpWidget(Div());
    await tester.pump();
    expect(controller.text, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('没有替代文字的图片仍有选区，文本结果为空字符串', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: controller,
          child: Image.memory(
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
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: controller,
          child: Div(
            style: Style(alignment: .topLeft),
            child: Div(
              key: key,
              style: Style(fontSize: 20, fontFamily: 'Ahem', userSelect: .all),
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
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    final first = GlobalKey();
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: controller,
          child: Scroll(
            key: scroll,
            children: <Widget>[for (var i = 0; i < 40; i++) _line('row $i', key: i == 0 ? first : null)],
          ),
        ),
      ),
    );
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.down(tester.getTopLeft(find.byKey(first)) + Offset(1, 10));
    await pointer.moveTo(Offset(80, 238));
    await tester.pump(Duration(milliseconds: 20));
    await tester.pump(Duration(milliseconds: 100));
    expect(scroll.currentState!.offset, greaterThan(0));
    expect(controller.text, isNotEmpty);
    await pointer.up();
    await pointer.removePointer();
    await tester.pump();
    final offset = scroll.currentState!.offset;
    await tester.pump(Duration(milliseconds: 100));
    expect(scroll.currentState!.offset, offset);
  });
}
