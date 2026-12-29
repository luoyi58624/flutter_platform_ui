import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

const _toolbarKey = ValueKey('selection-toolbar-visual');

void _usePlatform(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

Future<void> _showToolbar(WidgetTester tester) async {
  final editor = find.byWidgetPredicate((widget) => widget is CoreEditor);
  await tester.longPressAt(tester.getTopLeft(editor) + const Offset(120, 80));
  await tester.pumpAndSettle();
  expect(find.byKey(_toolbarKey).hitTestable(), findsOneWidget);
}

Future<void> _expectToolbarHidesDuringScroll(
  WidgetTester tester, {
  required EditorProbe editor,
  required ScrollState scroll,
  Axis axis = .vertical,
  required Offset delta,
}) async {
  final toolbar = find.byKey(_toolbarKey);
  final selection = editor.selection;
  double offset() => axis == .vertical ? scroll.offset2D.dy : scroll.offset2D.dx;
  final initialOffset = offset();
  expect(selection.isCollapsed, isFalse);
  final viewport = tester.getRect(find.byWidgetPredicate((widget) => widget is CoreEditor));
  final point = viewport.bottomRight - const .new(32, 24);
  TestGesture? gesture;
  try {
    if (axis == .horizontal) {
      // 不换行只开放横向溢出。正文仍按纵向识别触摸，横移由滚轮信号驱动。
      await tester.sendEventToBinding(PointerScrollEvent(position: point, scrollDelta: -delta));
    } else {
      gesture = await tester.startGesture(point, kind: .touch);
      await gesture.moveBy(delta / 2);
      await tester.pump(const .new(milliseconds: 16));
      await gesture.moveBy(delta / 2);
    }
    await tester.pump();
    // 等待工具条完成 110ms 退场，但还未到滚动结束后的 300ms 静置恢复时间。
    await tester.pump(const Duration(milliseconds: 120));
    expect(offset(), greaterThan(initialOffset), reason: '手势必须真的移动正文或祖先视口');
    expect(editor.selection, selection, reason: '普通滚动保留原有选区');
    expect(toolbar, findsNothing, reason: '滚动时应收起仍在视口内的选区工具条');
  } finally {
    await gesture?.up();
  }

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pumpAndSettle();
  expect(editor.selection, selection);
  expect(toolbar.hitTestable(), findsOneWidget, reason: '停止滚动后恢复原选区工具条');
  expect(tester.takeException(), isNull);
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group(platform.name, () {
      for (final axis in [Axis.vertical, Axis.horizontal]) {
        final direction = axis == Axis.vertical ? '纵向' : '横向';
        testWidgets('编辑器$direction滚动时隐藏工具条，停止后恢复且保留选区', (tester) async {
          _usePlatform(platform);
          final editor = EditorProbe(
            text: List.generate(40, (index) => 'alpha bravo charlie delta echo foxtrot golf hotel $index').join('\n'),
          );
          addTearDown(() async {
            await tester.pumpWidget(const Div());
            editor.dispose();
          });
          await tester.pumpWidget(
            ElTestApp(
              home: Div(
                style: Style(alignment: Alignment.center),
                child: Div(
                  style: const Style(width: 360, height: 240, fontSize: 16),
                  child: editor.editor(scrollbars: false, style: EditingStyle(), softWrap: axis == Axis.vertical),
                ),
              ),
            ),
          );

          await _showToolbar(tester);
          expect(editor.scroll.dimensionsOf(axis)!.max, greaterThan(0));
          await _expectToolbarHidesDuringScroll(
            tester,
            editor: editor,
            scroll: editor.scroll,
            axis: axis,
            delta: axis == .vertical ? const .new(0, -48) : const .new(-48, 0),
          );
        });
      }

      testWidgets('祖先视口滚动时仍隐藏编辑器工具条并在停止后恢复', (tester) async {
        _usePlatform(platform);
        final outer = GlobalKey<ScrollState>();
        final editor = EditorProbe(text: List.generate(6, (index) => 'alpha bravo $index').join('\n'));
        addTearDown(() async {
          await tester.pumpWidget(const Div());
          editor.dispose();
        });
        await tester.pumpWidget(
          ElTestApp(
            home: Div(
              style: Style(alignment: Alignment.center),
              child: Div(
                style: Style(width: 400, height: 400),
                child: Scroll(
                  key: outer,
                  children: [
                    const Div(style: Style(height: 48)),
                    Div(
                      style: const Style(height: 240, fontSize: 16),
                      child: editor.editor(scrollbars: false, style: const EditingStyle()),
                    ),
                    const Div(style: Style(height: 800)),
                  ],
                ),
              ),
            ),
          ),
        );

        await _showToolbar(tester);
        expect(editor.scroll.maxScrollExtent, 0, reason: '正文不溢出，由祖先视口接管这次触摸滚动');
        await _expectToolbarHidesDuringScroll(
          tester,
          editor: editor,
          scroll: outer.currentState!,
          delta: const Offset(0, -48),
        );
        expect(editor.scroll.offset, 0);
      });
    });
  }
}
