import 'dart:ui' as ui;

import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/rendering/line.dart';
import 'package:base_ui/src/cores/editable/rendering/placeholder.dart'
    show EditablePlaceholder, RenderEditablePlaceholder;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

Widget _host(Widget child) => ElTestApp(
  home: ElView(
    style: ElStyle(alignment: Alignment.center),
    child: ElView(style: const ElStyle(width: 320, height: 120, fontSize: 16), child: child),
  ),
);

Future<void> _control(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

String? Function() _recordClipboard(WidgetTester tester) {
  String? copied;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return () => copied;
}

void main() {
  testWidgets('空只读编辑器载入正文后可以全选复制', (tester) async {
    final copied = _recordClipboard(tester);
    final controller = EditorProbe();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _host(controller.editor(readOnly: true, placeholder: '请输入姓名', focusNode: focus, style: const EditingStyle())),
    );

    RenderEditablePlaceholder placeholder() =>
        tester.renderObject<RenderEditablePlaceholder>(find.byType(EditablePlaceholder));
    expect(placeholder().visible, isTrue);
    expect(focus.hasFocus, isFalse);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    await _control(tester, LogicalKeyboardKey.keyA);
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), isNull, reason: '占位信息不属于正文，空文档无法复制');
    expect(placeholder().visible, isTrue);

    controller.text = 'loaded text';
    await tester.pumpAndSettle();
    await _control(tester, LogicalKeyboardKey.keyA);
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), 'loaded text');
    expect(placeholder().visible, isFalse);

    controller.text = '';
    await tester.pumpAndSettle();
    await _control(tester, LogicalKeyboardKey.keyA);
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), 'loaded text', reason: '清空后复制不覆盖原有剪贴板');
    expect(placeholder().visible, isTrue);

    controller.text = 'reloaded text';
    await tester.pumpAndSettle();
    await _control(tester, LogicalKeyboardKey.keyA);
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), 'reloaded text');
    await tester.pumpWidget(const ElView());
  });

  testWidgets('只读编辑器复制保留组合字符和逻辑换行', (tester) async {
    final copied = _recordClipboard(tester);
    const text = '👩🏽‍💻 e\u0301 第一行有足够多的字让正文自动折行并保留组合字符\n第二行 🇨🇳';
    final controller = EditorProbe(text: text);
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(_host(controller.editor(readOnly: true, focusNode: focus, style: const EditingStyle())));
    focus.requestFocus();
    await tester.pump();
    final first = tester.renderObject<RenderEditableLine>(find.byType(EditableLine).first);
    expect(first.size.height, greaterThan(first.lineLayout.rowHeight));
    await _control(tester, LogicalKeyboardKey.keyA);
    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), text);
    await tester.pumpWidget(const ElView());
  });

  testWidgets('滚动只读长文后切回可编辑，点击已滚动的正文能正常定位光标', (tester) async {
    final text = List.generate(60, (index) => 'row $index text bravo').join('\n');
    final outer = ElSelectionController();
    final editor = EditorProbe(text: text);
    final focus = FocusNode();
    final readOnly = ValueNotifier(true);
    addTearDown(outer.dispose);
    addTearDown(editor.dispose);
    addTearDown(focus.dispose);
    addTearDown(readOnly.dispose);
    const head = ValueKey('page head');
    await tester.pumpWidget(
      ElTestApp(
        home: ElView(
          style: ElStyle(alignment: Alignment.topLeft),
          child: ElView(
            style: const ElStyle(fontSize: 20),
            child: ElDocsSelection(
              controller: outer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ElView(key: head, child: 'outer head one'),
                  ElView(
                    style: ElStyle(width: 340, height: 116),
                    child: ValueListenableBuilder(
                      valueListenable: readOnly,
                      builder: (context, value, child) =>
                          editor.editor(readOnly: value, focusNode: focus, style: EditingStyle()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    Future<void> click(Offset position) async {
      await mouse.down(position);
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final view = find.byWidgetPredicate((widget) => widget is CoreEditor);
    final point = tester.getTopLeft(view) + const Offset(77, 10);
    await click(point);
    await _control(tester, LogicalKeyboardKey.keyA);
    final scrollable = find.descendant(of: view, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scrollable.first).position;
    position.jumpTo(480);
    await tester.pumpAndSettle();
    expect(outer.text, text);

    await click(tester.getCenter(find.byKey(head)));
    expect(focus.hasFocus, isFalse);
    readOnly.value = false;
    await tester.pumpAndSettle();
    final clickedLine = tester
        .hitTestOnBinding(point)
        .path
        .map((entry) => entry.target)
        .whereType<RenderEditableLine>()
        .single;
    final start = clickedLine.lineLayout.start;
    final end = start + clickedLine.lineLayout.text.length;
    await click(point);
    await mouse.removePointer();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(focus.hasFocus, isTrue);
    expect(editor.selection.isCollapsed, isTrue);
    expect(editor.selection.extentOffset, inInclusiveRange(start, end));
    await tester.pumpWidget(const ElView());
  });

  testWidgets('只读时关闭触摸菜单和句柄仍可以长按选中文字', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = EditorProbe(text: 'hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        controller.editor(
          readOnly: true,
          enabledSelectionToolbar: false,
          enabledSelectionHandles: false,

          style: const EditingStyle(),
        ),
      ),
    );
    final editor = find.byWidgetPredicate((widget) => widget is CoreEditor);
    await tester.longPressAt(tester.getTopLeft(editor) + const Offset(24, 8));
    await tester.pumpAndSettle();

    final line = tester.renderObject<RenderEditableLine>(find.byType(EditableLine).first);
    expect(line.scope.documentSelection, isNotNull);
    final toolbar = find.byKey(const ValueKey('selection-toolbar-visual'));
    final handles = find.byKey(const ValueKey('selection-handle-visual'));
    expect((toolbar: toolbar.evaluate().length, handles: handles.evaluate().length), (toolbar: 0, handles: 0));
    await tester.pumpWidget(const ElView());
  });

  testWidgets('嵌套只读编辑器的控件开关即时生效，外层仍按自身配置显示', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final messenger = tester.binding.defaultBinaryMessenger;
    // 本例只验证控件开关，明确返回空系统动作目录，不等待平台通道。
    messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.processText, null));
    final editor = EditorProbe(text: 'hello world');
    final document = ElSelectionController();
    final controls = ValueNotifier((handles: false, toolbar: false));
    addTearDown(editor.dispose);
    addTearDown(document.dispose);
    addTearDown(controls.dispose);
    const pageText = ValueKey('document text');
    await tester.pumpWidget(
      _host(
        ElDocsSelection(
          controller: document,
          child: Column(
            children: [
              const ElView(key: pageText, child: 'page text'),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: controls,
                  builder: (context, visibility, _) => editor.editor(
                    readOnly: true,
                    enabledSelectionHandles: visibility.handles,
                    enabledSelectionToolbar: visibility.toolbar,

                    style: EditingStyle(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final toolbar = find.byKey(const ValueKey('selection-toolbar-visual'));
    final handles = find.byKey(const ValueKey('selection-handle-visual'));
    await tester.longPressAt(
      tester.getTopLeft(find.byWidgetPredicate((widget) => widget is CoreEditor)) + const Offset(24, 8),
    );
    await tester.pumpAndSettle();
    expect(document.text, 'hello');
    expect(toolbar, findsNothing);
    expect(handles, findsNothing);

    controls.value = (handles: true, toolbar: false);
    await tester.pumpAndSettle();
    expect(toolbar, findsNothing);
    expect(handles, findsNWidgets(2));

    controls.value = (handles: false, toolbar: true);
    await tester.pumpAndSettle();
    expect(toolbar, findsOneWidget);
    expect(handles, findsNothing);

    controls.value = (handles: false, toolbar: false);
    await tester.pumpAndSettle();
    await tester.longPressAt(tester.getTopLeft(find.byKey(pageText)) + const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(document.text, 'page');
    expect(toolbar, findsOneWidget);
    expect(handles, findsNWidgets(2));
    await tester.pumpWidget(const ElView());
  });

  testWidgets('可编辑切换为只读后撤下旧编辑选区的高亮', (tester) async {
    final controller = EditorProbe(text: 'first second');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    Widget app({required bool readOnly}) => _host(
      controller.editor(readOnly: readOnly, retainSelectionOnBlur: true, focusNode: focus, style: EditingStyle()),
    );

    await tester.pumpWidget(app(readOnly: false));
    focus.requestFocus();
    await tester.pump();
    controller.setSelection(const TextSelection(baseOffset: 0, extentOffset: 5));
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.pumpWidget(app(readOnly: true));
    await tester.pump();

    expect(focus.hasFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    final line = tester.renderObject<RenderEditableLine>(find.byType(EditableLine).first);
    expect(line.scope.documentSelection, isNull);
    final layout = tester.allRenderObjects.firstWhere(
      (render) => render.runtimeType.toString() == '_RenderEditableLayout',
    );
    expect(layout, isNot(paints..path(color: line.scope.config.selectionColor)));
    await tester.pumpWidget(const ElView());
  });

  testWidgets('只读编辑器三击空行后，高亮与复制都包含这个换行符', (tester) async {
    final copied = _recordClipboard(tester);
    final controller = EditorProbe(text: 'first\n\nlast');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller.editor(readOnly: true, style: const EditingStyle())));
    final blank = tester
        .renderObjectList<RenderEditableLine>(find.byType(EditableLine))
        .singleWhere((line) => line.index == 1);
    final position = blank.localToGlobal(blank.size.center(Offset.zero));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    for (var click = 0; click < 3; click++) {
      await mouse.down(position);
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 40));
    }
    await mouse.removePointer();
    await tester.pumpAndSettle();

    await _control(tester, LogicalKeyboardKey.keyC);
    expect(copied(), '\n');
    final layout = tester.allRenderObjects.firstWhere(
      (render) => render.runtimeType.toString() == '_RenderEditableLayout',
    ) as RenderBox;
    final marker = blank.selectionBands(blank.scope.visibleSelection)!.rects.single;
    expect(
      layout,
      paints..path(
        color: blank.scope.config.selectionColor,
        includes: [layout.globalToLocal(blank.localToGlobal(marker.center))],
        excludes: [layout.globalToLocal(position)],
      ),
    );
    expect(blank, isNot(paints..rect(color: blank.scope.config.selectionColor)));
    await tester.pumpWidget(const ElView());
  });

  for (final radius in [0.0, 4.0]) {
    testWidgets('只读选区在小数像素位置贴合首尾部分行和中间整行：radius=$radius', (tester) async {
      const first = '0123456789';
      const wrapped = '0123456789012345678901234567890123456789';
      final controller = EditorProbe(text: '$first\n$wrapped\n$first');
      final document = ElSelectionController();
      addTearDown(controller.dispose);
      addTearDown(document.dispose);
      const boundaryKey = ValueKey('selection-image');
      await tester.pumpWidget(
        ElTestApp(
          home: ElView(
            style: ElStyle(alignment: Alignment.topLeft),
            child: RepaintBoundary(
              key: boundaryKey,
              child: ElView(
                style: ElStyle(bgColor: Color(0xFFFFFFFF)),
                child: ElView(
                  style: ElStyle(padding: const EdgeInsets.only(top: 4.25, left: 2.5)),
                  child: ElView(
                    style: const ElStyle(
                      width: 170,
                      height: 145,
                      fontSize: 13.7,
                      color: Color(0x00000000),
                      onSelection: ElStyle(bgColor: Color(0x804060A0)),
                    ),
                    child: ElDocsSelection(
                      controller: document,
                      child: controller.editor(readOnly: true, selectionExtendToLineEnd: true, selectionRadius: radius),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
      final lines = tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList()
        ..sort((a, b) => a.index.compareTo(b.index));
      expect(lines[1].lineLayout.height, greaterThan(lines[1].lineLayout.rowHeight));
      Offset at(RenderEditableLine line, int offset) =>
          line.localToGlobal(line.lineLayout.caretRect(offset, TextAffinity.downstream, 0).center);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.down(at(lines.first, 1));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveTo(at(lines.last, 9));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(document.text, '${first.substring(1)}\n$wrapped\n${first.substring(0, 9)}');

      await tester.runAsync(() async {
        const ratio = 2.625;
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          final start = boundary.globalToLocal(at(lines.first, 4));
          final end = boundary.globalToLocal(at(lines.last, 4));
          final x = (start.dx * ratio).floor();
          int redAt(int y) => bytes.getUint8((y * image.width + x) * 4);
          final firstPixel = (start.dy * ratio).floor();
          final lastPixel = (end.dy * ratio).floor();
          final red = redAt(firstPixel);
          expect(red, inInclusiveRange(158, 160), reason: '采样从选区内部开始');
          for (var y = firstPixel; y <= lastPixel; y++) {
            expect(redAt(y), red, reason: '跨越选区行边界的物理像素 $y');
          }
        } finally {
          image.dispose();
        }
      });
      await tester.pumpWidget(const ElView());
    });
  }
}
