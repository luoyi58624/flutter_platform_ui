import 'dart:async';

import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/core.dart' show SelectionHandleGeometry, selectionHandleVisualKey;
import 'package:base_ui/src/cores/selection/core/host.dart' show SelectionHost, selectionLensGeometry;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show MethodChannel, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_finders.dart' show ElTextFinders;
import '../support/components.dart';
import '../support/selection.dart' show mockClipboard;

MagnifierInfo _info({Offset gesture = const Offset(250, 310)}) => MagnifierInfo(
  globalGesturePosition: gesture,
  caretRect: const Rect.fromLTWH(250, 300, 2, 20),
  currentLineBoundaries: const Rect.fromLTRB(20, 300, 780, 320),
  fieldBounds: const Rect.fromLTWH(20, 100, 760, 400),
);

class _Components extends Components {
  @override
  late final MagnifierStyle magnifierStyle = _PresetStyle(this);
}

class _PresetStyle extends MagnifierStyle {
  const _PresetStyle(this.components);

  final Components components;

  @override
  Size get size => const Size(72, 32);

  @override
  Widget build(BuildContext context, {required Offset focalPointOffset, required double opacity}) {
    expect(ComponentProvider.of(context), same(components));
    return const Div(key: _presetKey);
  }
}

class _NoMagnifier extends Components {
  @override
  MagnifierStyle? get magnifierStyle => null;
}

const _presetKey = ValueKey('preset-magnifier');

Widget _document({Components? components, Widget child = _content}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  debugShowCheckedModeBanner: false,
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: ComponentProvider(components: components ?? const TestComponents(), child: child),
);

const _content = Div(
  style: Style(alignment: Alignment.topLeft),
  child: Div(
    style: Style(padding: EdgeInsets.all(80)),
    child: DocsSelection(
      child: Div(
        style: Style(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
        child: 'hello world again',
      ),
    ),
  ),
);

const _editor = Div(
  style: Style(padding: EdgeInsets.all(80), fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
  child: Editable(initialText: 'hello world again', scrollbars: false),
);

void main() {
  for (final editable in [false, true]) {
    testWidgets('${editable ? "编辑器" : "文档"}长按后默认句柄对齐选区，拖动末端扩选后可复制', (tester) async {
      final clipboard = mockClipboard(tester);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.processText, null));
      await tester.pumpWidget(_document(components: const Components(), child: editable ? _editor : _content));
      final root = find.byType(editable ? Editable : DocsSelection);
      await tester.longPressAt(tester.getTopLeft(root) + const Offset(130, 10));
      await tester.pumpAndSettle();
      final handles = find.byKey(selectionHandleVisualKey);
      expect(handles, findsNWidgets(2));
      expect(find.byType(FloatingToolbar), findsOneWidget);
      final session = tester.widget<SelectionHost>(find.byType(SelectionHost)).session!;
      final points = session.endpointsListenable.value!;
      final start = tester.getRect(handles.first);
      final end = tester.getRect(handles.last);
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      expect(ios ? start.bottomCenter : start.topRight, points.start.globalBottom);
      expect(ios ? end.topCenter + Offset(0, points.end.lineHeight) : end.topLeft, points.end.globalBottom);
      final gesture = await tester.startGesture(end.center);
      await gesture.moveBy(const Offset(48, 0));
      await tester.pumpAndSettle();
      expect(session.isHandleDragInProgress, isTrue);
      expect(session.endpointsListenable.value!.end.globalBottom.dx, greaterThan(points.end.globalBottom.dx));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(session.isHandleDragInProgress, isFalse);
      await tester.tap(find.elText('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard(), startsWith('world '));
      expect(find.byType(FloatingToolbar), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  }

  testWidgets('连续拖动只更新投影，稳定的句柄和正文宿主不逐帧构建', (tester) async {
    await tester.pumpWidget(_document());
    final origin = tester.getTopLeft(find.byType(DocsSelection));
    final gesture = await tester.startGesture(origin + const Offset(130, 10));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pumpAndSettle();
    final before = tester.getCenter(find.byType(Magnifier));
    final rebuilds = <Widget>[];
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, built) {
      final widget = element.widget;
      if (widget.key == const ValueKey('selection-handle-visual') ||
          widget is ContextMenu ||
          widget is DocsSelection ||
          widget is SelectionHost) {
        rebuilds.add(widget);
      }
    };
    try {
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    expect(tester.getCenter(find.byType(Magnifier)).dx - before.dx, closeTo(96, 1));
    expect(rebuilds, isEmpty);
    await gesture.cancel();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Android 主栏进退场独立于系统动作查询，超时后图标只在重开时参与布局', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const icons = MethodChannel('el/android_process_text_icons');
    final pending = Completer<Map<String, String>>();
    var queries = 0;
    messenger.setMockMethodCallHandler(SystemChannels.processText, (call) async {
      if (call.method == 'ProcessText.queryTextActions') {
        queries++;
        return pending.future;
      }
      expect(call.arguments, ['lookup', 'hello', false]);
      return 'HELLO';
    });
    messenger.setMockMethodCallHandler(icons, (_) async => {});
    addTearDown(() {
      messenger.setMockMethodCallHandler(icons, null);
      messenger.setMockMethodCallHandler(SystemChannels.processText, null);
    });
    await tester.pumpWidget(_document(child: _editor));
    final root = find.byType(Editable);
    final editor = tester.state<EditableState>(root);
    final toolbar = find.byKey(const ValueKey('selection-toolbar-visual'));
    await tester.longPressAt(tester.getTopLeft(root) + const Offset(130, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(toolbar, findsNothing);
    await tester.pump(const Duration(milliseconds: 81));
    await tester.pump();
    final size = tester.getSize(toolbar);
    final start = tester.getRect(toolbar);
    expect(start.width / size.width, closeTo(.79, .01));
    await tester.pump(const Duration(milliseconds: 46));
    expect(tester.getRect(toolbar).width, inExclusiveRange(start.width, size.width));
    await tester.pumpAndSettle();
    expect(tester.getRect(toolbar).width, closeTo(size.width, .01));
    pending.complete({'lookup': 'Lookup'});
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Div && w.child == 'Lookup'), findsNothing);
    expect(tester.getSize(toolbar), size);
    final session = tester.widget<SelectionHost>(find.byType(SelectionHost)).session!;
    session.hideToolbar();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    expect(tester.getRect(toolbar).width, inExclusiveRange(start.width, size.width));
    await tester.pumpAndSettle();
    expect(toolbar, findsNothing);
    editor.setSelection(const TextSelection(baseOffset: 0, extentOffset: 5));
    session.showChrome();
    await tester.pumpAndSettle();
    expect(queries, 1);
    await tester.tap(find.byWidgetPredicate((w) => w is Div && w.child == 'Lookup'));
    await tester.pumpAndSettle();
    expect(editor.text, 'HELLO world again');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('共用放大镜避开安全区和键盘，采样相对最终矩形换算', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(300, 400),
          padding: EdgeInsets.fromLTRB(10, 20, 10, 20),
          viewInsets: EdgeInsets.only(bottom: 180),
        ),
        child: Builder(
          builder: (context) {
            final (rect, sample) = selectionLensGeometry(
              context,
              _info(gesture: const Offset(400, 310)),
              const Size(100, 50),
              1,
            );
            expect(rect, const Rect.fromLTWH(190, 170, 100, 50));
            expect(sample, const Offset(400, 310));
            return const Div(style: Style(width: 0, height: 0));
          },
        ),
      ),
    );
  });

  testWidgets('文档拖选时弹层沿用正文所在的组件预设', (tester) async {
    await tester.pumpWidget(_document(components: _Components()));
    final point = tester.getTopLeft(find.byType(DocsSelection)) + Offset(130, 10);
    final gesture = await tester.startGesture(point);
    await tester.pump(Duration(milliseconds: 500));
    await gesture.moveBy(Offset(24, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsOneWidget);
    expect(tester.getSize(find.byKey(_presetKey)), const Size(72, 32));
    expect(find.byType(RawMagnifier), findsNothing);
    await tester.pumpWidget(_document(components: const Components()));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsNothing);
    expect(find.byType(RawMagnifier), findsOneWidget);
    await tester.pumpWidget(_document(components: _NoMagnifier()));
    await tester.pumpAndSettle();
    expect(find.byType(RawMagnifier), findsNothing);
    await tester.pumpWidget(_document(components: _Components()));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('编辑器长按拖选时使用默认平台镜框，松手后收起', (tester) async {
      await tester.pumpWidget(_document(components: const Components(), child: _editor));
      final point = tester.getTopLeft(find.byType(Editable)) + const Offset(130, 10);
      final gesture = await tester.startGesture(point);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(24, 0));
      await tester.pumpAndSettle();
      final lens = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
      expect(lens.size, platform == TargetPlatform.iOS ? const Size(80, 47.5) : const Size(100, 48));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));

    testWidgets('平台采样点和进场位置由宿主计算', (tester) async {
      await tester.pumpWidget(_document());
      final context = tester.element(find.byType(DocsSelection));
      final ios = platform == TargetPlatform.iOS;
      final size = ios ? const Size(80, 47.5) : const Size(100, 48);
      final (rect, sample) = selectionLensGeometry(context, _info(), size, 1);
      final (start, _) = selectionLensGeometry(context, _info(), size, 0);
      expect(sample, const Offset(250, 310));
      expect(rect, ios ? const Rect.fromLTWH(210, 236.5, 80, 47.5) : const Rect.fromLTWH(200, 244, 100, 48));
      expect(start.top - rect.top, ios ? 26 : 0);
    }, variant: TargetPlatformVariant.only(platform));
  }
}
