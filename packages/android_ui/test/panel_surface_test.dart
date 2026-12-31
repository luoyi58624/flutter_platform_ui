import 'dart:ui' as ui;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  double contrast(Color ink, Color surface) {
    final a = Color.alphaBlend(ink, surface).computeLuminance() + .05;
    final b = surface.computeLuminance() + .05;
    return a > b ? a / b : b / a;
  }

  Future<Color> pixel(WidgetTester tester, GlobalKey frame, Offset point) async {
    final boundary = frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late Color result;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final offset = 4 * (point.dy.floor() * image.width + point.dx.floor());
        result = Color.fromARGB(255, bytes.getUint8(offset), bytes.getUint8(offset + 1), bytes.getUint8(offset + 2));
      } finally {
        image.dispose();
      }
    });
    return result;
  }

  for (final dialog in [true, false]) {
    testWidgets('${dialog ? "确认框" : "抽屉"}以实际蒙层底色选择前景，穿透不改变绘制，透明遮罩不重复合成', (tester) async {
      for (final (mode, page, scrim, fill) in const [
        (Brightness.light, Color(0xfff5f5f5), Color(0x99000000), Color(0x33000000)),
        (Brightness.dark, Color(0xff181818), Color(0xaafff8ee), Color(0x44000000)),
        (Brightness.light, Color(0xfff5f5f5), Color(0x00000000), Color(0x33000000)),
      ]) {
        final frame = GlobalKey();
        final origin = GlobalKey();
        final marker = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: frame,
            child: AndroidTestHost.build(
              Div(
                style: Style(bgColor: page, vars: {Tokens.currentBgColor: page}),
                child: SizedBox.expand(key: origin),
              ),
              brightness: mode,
              direction: .rtl,
            ),
          ),
        );
        final context = origin.currentContext!;
        final child = Div(key: marker, child: '正文');
        final pending = dialog
            ? AndroidDialogConfirm.show(
                context,
                title: '确认操作',
                modalColor: scrim,
                ignoreModalPointer: true,
                style: Style(bgColor: fill),
                child: child,
              )
            : AndroidDrawer.show<bool>(
                context,
                modalColor: scrim,
                ignoreModalPointer: true,
                style: Style(bgColor: fill),
                child: Padding(padding: const EdgeInsets.all(24), child: child),
              );
        await tester.pumpAndSettle();
        final vars = Div.of(marker.currentContext!);
        expect(Directionality.of(marker.currentContext!), TextDirection.rtl);
        final actual = await pixel(tester, frame, tester.getTopLeft(find.byKey(marker)) - const Offset(8, 4));
        final expected = Color.alphaBlend(fill, Color.alphaBlend(scrim, page));
        expect(vars.currentBgColor, expected);
        for (final channel in [(actual.r, expected.r), (actual.g, expected.g), (actual.b, expected.b)]) {
          expect(channel.$1, closeTo(channel.$2, 2 / 255));
        }
        expect(contrast(vars.currentColor, actual), greaterThanOrEqualTo(4.5));
        expect(contrast(vars.textStyle.color!, actual), greaterThanOrEqualTo(4.5));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await pending, dialog ? false : isNull);
      }
    });
  }

  testWidgets('键盘挤压时长标题与正文一起滚动，确认始终可点，输入焦点和草稿不重挂', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(280, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final origin = GlobalKey();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(AndroidTestHost.build(SizedBox.expand(key: origin), direction: .rtl));
    const action = '确认并提交';
    final result = AndroidDialogConfirm.show(
      origin.currentContext!,
      title: '确认删除所选的 24 张旅行照片吗？',
      confirmText: action,
      cancelText: '返回列表',
      child: Column(
        mainAxisSize: .min,
        children: [
          AndroidInput(autofocus: true, focusNode: focus),
          Div(child: '照片将在回收站中保留 30 天。' * 10),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byType(AndroidInput);
    final state = tester.state<InputState>(input);
    state.insertText('保留');
    await tester.pump();
    final confirm = find.byWidgetPredicate((w) => w is AndroidButton && w.child == action);
    final body = find.ancestor(of: input, matching: find.byType(Scroll)).first;
    final scroll = Scroll.maybeOf(tester.element(input), axis: .vertical)!;
    for (final inset in [500.0, 0.0, 500.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state<InputState>(input), same(state));
      expect(state.text, '保留');
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.getBottomRight(confirm).dy, lessThanOrEqualTo(750 - inset));
      expect(tester.getSize(body).height, greaterThan(48));
      expect(scroll.maxScrollExtent, greaterThan(0));
    }
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(confirm.hitTestable(), findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });
}
