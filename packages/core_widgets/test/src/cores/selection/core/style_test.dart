import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../../div/support/el_finders.dart' show ElTextFinders;
import '../support/components.dart' show TestSelectionComponents;
import '../support/selection.dart' show mockClipboard;

MagnifierInfo _info({Offset gesture = const Offset(250, 310)}) => MagnifierInfo(
  globalGesturePosition: gesture,
  caretRect: const Rect.fromLTWH(250, 300, 2, 20),
  currentLineBoundaries: const Rect.fromLTRB(20, 300, 780, 320),
  fieldBounds: const Rect.fromLTWH(20, 100, 760, 400),
);

class _PresetStyle extends SelectionStyle {
  @override
  Size get magnifierSize => const Size(72, 32);

  @override
  SelectionMagnifierBuilder get magnifierBuilder =>
      (context, {required size, required focalPointOffset, required opacity}) {
        expect(Components.instance.selectionStyle, same(this));
        expect(size, magnifierSize);
        return const Div(key: _presetKey);
      };
}

class const _MenuProbe(final SelectionMenuBuilder build) extends SelectionStyle {
  @override
  SelectionMenuBuilder get contextMenuBuilder => build;
  @override
  SelectionMenuBuilder get floatingToolbarBuilder => build;
}

class _NoMagnifier extends SelectionStyle {
  @override
  SelectionMagnifierBuilder? get magnifierBuilder => null;
}

/// 异步内容就绪后才挂载定位节点，进退场仍交由选区宿主处理。
class const _DelayedToolbar(final Future<void> ready) extends SelectionStyle {
  @override
  SelectionMenuBuilder get floatingToolbarBuilder =>
      (context, state) => FutureBuilder<void>(
        future: ready,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
          final text = state.selectedText;
          return SelectionMenus.toolbarWith(
            state,
            items: SelectionMenus.items(
              context,
              state,
              trailing: [
                if (state.canReplace && text != null)
                  MenuItem(title: '大写', onPressed: () => state.replace(text.toUpperCase())),
              ],
            ),
          );
        },
      );
}

const _presetKey = ValueKey('preset-magnifier');

Widget _document({SelectionStyle? style, Widget? child}) {
  Components.instance = TestSelectionComponents(style);
  return App(
    child: WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        transitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => builder(context),
      ),
      builder: (_, navigator) => navigator!,
      home:
          child ??
          Div(
            style: const .new(alignment: .topLeft),
            child: Div(
              style: const .new(padding: .all(80)),
              child: DocsSelection(
                child: const Div(
                  style: Style(fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
                  child: 'hello world again',
                ),
              ),
            ),
          ),
    ),
  );
}

const _editor = Div(
  style: Style(padding: EdgeInsets.all(80), fontFamily: 'Ahem', fontSize: 20, lineHeight: 1),
  child: Editable(initialText: 'hello world again', scrollbars: false),
);

void main() {
  for (final pointer in [true, false]) {
    testWidgets('正文已避让键盘，打开中的选区菜单仍实时跟随根浮层 pointer=$pointer', (tester) async {
      addTearDown(tester.view.reset);
      final menus = <SelectionMenuState>{};
      final style = _MenuProbe((_, state) {
        menus.add(state);
        return const SizedBox.shrink();
      });
      await tester.pumpWidget(
        _document(
          style: style,
          child: const MediaQuery(
            data: MediaQueryData(size: Size(800, 600)),
            child: _editor,
          ),
        ),
      );
      final point = tester.getTopLeft(find.byType(Editable)) + const Offset(130, 10);
      if (pointer) {
        final mouse = await tester.startGesture(point, kind: .mouse, buttons: kSecondaryMouseButton);
        await mouse.up();
      } else {
        await tester.longPressAt(point);
      }
      await tester.pumpAndSettle();
      expect(menus.single.type, pointer ? SelectionMenuType.contextMenu : SelectionMenuType.floatingToolbar);
      for (final height in [240.0, 300.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: height * tester.view.devicePixelRatio);
        await tester.pumpAndSettle();
        expect(menus.single.geometry.value.viewport.bottom, 600 - height);
        expect(menus.single.isActive, isTrue);
      }
    });
  }

  for (final editable in [false, true]) {
    testWidgets('${editable ? "编辑器" : "文档"}长按后默认句柄对齐选区，拖动末端扩选后可复制', (tester) async {
      final clipboard = mockClipboard(tester);
      await tester.pumpWidget(_document(style: const SelectionStyle(), child: editable ? _editor : null));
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
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.windows}));
  }

  testWidgets('连续拖动只更新投影，稳定的句柄和正文宿主不逐帧构建', (tester) async {
    await tester.pumpWidget(_document());
    final origin = tester.getTopLeft(find.byType(DocsSelection));
    final gesture = await tester.startGesture(origin + const Offset(130, 10));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pumpAndSettle();
    final before = tester.getCenter(find.byType(RawMagnifier));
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
    expect(tester.getCenter(find.byType(RawMagnifier)).dx - before.dx, closeTo(96, 1));
    expect(rebuilds, isEmpty);
    await gesture.cancel();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Android 工具栏异步就绪后才进场，重开后自定义命令替换当前选区', (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(_document(style: _DelayedToolbar(pending.future), child: _editor));
    final root = find.byType(Editable);
    final editor = tester.state<EditableState>(root);
    final toolbar = find.byKey(selectionToolbarKey);
    await tester.longPressAt(tester.getTopLeft(root) + const Offset(130, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(toolbar, findsNothing);
    pending.complete();
    await tester.pump();
    await tester.pump();
    final size = tester.getSize(toolbar);
    final start = tester.getRect(toolbar);
    expect(start.width / size.width, closeTo(.79, .01));
    await tester.pump(const Duration(milliseconds: 46));
    expect(tester.getRect(toolbar).width, inExclusiveRange(start.width, size.width));
    await tester.pumpAndSettle();
    expect(tester.getRect(toolbar).width, closeTo(size.width, .01));
    expect(find.elText('大写'), findsOneWidget);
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
    await tester.tap(find.elText('大写'));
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
    await tester.pumpWidget(_document(style: _PresetStyle()));
    final point = tester.getTopLeft(find.byType(DocsSelection)) + Offset(130, 10);
    final gesture = await tester.startGesture(point);
    await tester.pump(Duration(milliseconds: 500));
    await gesture.moveBy(Offset(24, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsOneWidget);
    expect(tester.getSize(find.byKey(_presetKey)), const Size(72, 32));
    expect(find.byType(RawMagnifier), findsNothing);
    await tester.pumpWidget(_document(style: const SelectionStyle()));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsNothing);
    expect(find.byType(RawMagnifier), findsOneWidget);
    await tester.pumpWidget(_document(style: _NoMagnifier()));
    await tester.pumpAndSettle();
    expect(find.byType(RawMagnifier), findsNothing);
    await tester.pumpWidget(_document(style: _PresetStyle()));
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byKey(_presetKey), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('减少动态效果时保留选区镜框，不等待入场或跟随补间', (tester) async {
    await tester.pumpWidget(
      _document(
        style: const .new(feedbackPlatform: .iOS),
        child: const MediaQuery(
          data: .new(size: .new(800, 600), disableAnimations: true),
          child: _editor,
        ),
      ),
    );
    final at = tester.getTopLeft(find.byType(Editable)) + const .new(130, 10);
    final gesture = await tester.startGesture(at);
    await tester.pump(const .new(milliseconds: 600));
    await gesture.moveBy(const .new(24, 0));
    await tester.pumpAndSettle();
    final motion = tester.widget<SelectionMagnifierMotion>(find.byType(SelectionMagnifierMotion));
    expect(motion.duration, Duration.zero);
    final lens = find.byType(RawMagnifier);
    final first = tester.getCenter(lens);
    await gesture.moveBy(const .new(40, 0));
    await tester.pump();
    expect(tester.getCenter(lens).dx - first.dx, closeTo(40, .1));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('选区预设覆盖设备时，手柄、镜框、采样与拖动同步切换', (tester) async {
      final ios = platform != .iOS;
      final style = SelectionStyle(feedbackPlatform: ios ? .iOS : .android);
      expect(style.handleBuilder, ios ? buildIosHandle : buildAndroidHandle);
      await tester.pumpWidget(_document(style: style, child: _editor));
      final at = tester.getTopLeft(find.byType(Editable)) + const .new(130, 10);
      final gesture = await tester.startGesture(at);
      await tester.pump(const .new(milliseconds: 600));
      await gesture.moveBy(const .new(24, 0));
      await tester.pumpAndSettle();
      final lens = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
      expect(lens.size, style.magnifierSize);
      expect(lens.focalPointOffset.dy, closeTo(ios ? 49.75 : 42, 1));
      final motion = tester.widget<SelectionMagnifierMotion>(find.byType(SelectionMagnifierMotion));
      expect(motion.trackHorizontal, ios);
      expect(motion.duration.inMilliseconds, ios ? 45 : 100);
      expect(defaultTargetPlatform, platform);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byType(RawMagnifier), findsNothing);
    }, variant: TargetPlatformVariant.only(platform));

    testWidgets('编辑器长按拖选时使用默认平台镜框，松手后收起', (tester) async {
      await tester.pumpWidget(_document(style: const SelectionStyle(), child: _editor));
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
