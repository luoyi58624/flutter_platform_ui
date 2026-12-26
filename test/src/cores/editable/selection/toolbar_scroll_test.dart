import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

const _toolbarKey = ValueKey('selection-toolbar-visual');

void _usePlatform(WidgetTester tester, TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  final messenger = tester.binding.defaultBinaryMessenger;
  // 系统扩展动作不影响本例，直接返回空目录，避免工具条等待平台查询。
  messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
  addTearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.processText, null);
    debugDefaultTargetPlatformOverride = null;
  });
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
  required ScrollController scroll,
  required Offset delta,
}) async {
  final toolbar = find.byKey(_toolbarKey);
  final selection = editor.selection;
  final initialOffset = scroll.offset;
  expect(selection.isCollapsed, isFalse);
  final viewport = tester.getRect(find.byWidgetPredicate((widget) => widget is CoreEditor));
  final gesture = await tester.startGesture(viewport.bottomRight - const Offset(32, 24), kind: PointerDeviceKind.touch);
  try {
    // 首段越过触摸容差以取得滚动手势，第二段才实际移动正文。
    await gesture.moveBy(delta / 2);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(delta / 2);
    await tester.pump();
    // 等待工具条完成 110ms 退场，但还未到滚动结束后的 300ms 静置恢复时间。
    await tester.pump(const Duration(milliseconds: 120));
    expect(scroll.offset, greaterThan(initialOffset), reason: '手势必须真的移动正文或祖先视口');
    expect(editor.selection, selection, reason: '普通滚动保留原有选区');
    expect(toolbar, findsNothing, reason: '滚动时应收起仍在视口内的选区工具条');
  } finally {
    await gesture.up();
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
          _usePlatform(tester, platform);
          final vertical = ScrollController();
          final horizontal = ScrollController();
          final editor = EditorProbe(
            text: List.generate(40, (index) => 'alpha bravo charlie delta echo foxtrot golf hotel $index').join('\n'),
            scrollController: vertical,
            horizontalScrollController: horizontal,
          );
          addTearDown(() async {
            await tester.pumpWidget(const Div());
            editor.dispose();
            vertical.dispose();
            horizontal.dispose();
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
          final scroll = axis == Axis.vertical ? vertical : horizontal;
          expect(scroll.position.maxScrollExtent, greaterThan(0));
          await _expectToolbarHidesDuringScroll(
            tester,
            editor: editor,
            scroll: scroll,
            delta: axis == Axis.vertical ? const Offset(0, -48) : const Offset(-48, 0),
          );
        });
      }

      testWidgets('祖先视口滚动时仍隐藏编辑器工具条并在停止后恢复', (tester) async {
        _usePlatform(tester, platform);
        final outer = ScrollController();
        final inner = ScrollController();
        final editor = EditorProbe(
          text: List.generate(6, (index) => 'alpha bravo $index').join('\n'),
          scrollController: inner,
        );
        addTearDown(() async {
          await tester.pumpWidget(const Div());
          editor.dispose();
          outer.dispose();
          inner.dispose();
        });
        await tester.pumpWidget(
          ElTestApp(
            home: Div(
              style: Style(alignment: Alignment.center),
              child: Div(
                style: Style(width: 400, height: 400),
                child: Scroll(
                  controller: outer,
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
        expect(inner.position.maxScrollExtent, 0, reason: '正文不溢出，由祖先视口接管这次触摸滚动');
        await _expectToolbarHidesDuringScroll(tester, editor: editor, scroll: outer, delta: const Offset(0, -48));
        expect(inner.offset, 0);
      });
    });
  }
}
