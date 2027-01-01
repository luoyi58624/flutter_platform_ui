import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const target = Div(style: Style(width: 48, height: 48));
  final trigger = find.byWidget(target);
  final bubble = find.byType(PopupBubble);
  final message = find.byWidgetPredicate((w) => w is Div && w.child == '复制');

  testWidgets('桌面悬停 500 毫秒显示无箭头提示，目标聚焦时按 Escape 收起', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final button = Button(
      style: const .new(padding: .zero),
      focusNode: focus,
      onTap: (_) {},
      child: target,
    );
    await tester.pumpWidget(
      App(
        child: ElTestApp(
          home: Center(
            child: Tooltip(message: '复制', child: button),
          ),
        ),
      ),
    );
    expect(find.semantics.byPredicate((node) => node.tooltip == '复制'), findsOne);
    focus.requestFocus();
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(trigger));
    await tester.pump(const Duration(milliseconds: 499));
    expect(message, findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(message, findsOneWidget);
    expect(bubble, findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.getBottomLeft(message).dy, tester.getTopLeft(trigger).dy - 8 - 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await mouse.removePointer();
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('移动端长按显示箭头，暗色背景只绘制一次，三秒后自动收起', (tester) async {
    const ink = Color(0xcc003366);
    await tester.pumpWidget(
      const ElTestApp(
        home: ThemeModeProvider(
          data: ThemeModeData(brightness: .dark),
          child: Center(
            child: Tooltip(
              message: '复制',
              placement: .right,
              spacing: 12,
              style: Style(
                onDark: Style(bgColor: ink, borderRadius: BorderRadius.all(Radius.circular(12))),
              ),
              child: target,
            ),
          ),
        ),
      ),
    );
    await tester.longPressAt(tester.getCenter(trigger));
    await tester.pumpAndSettle();
    final panel = tester.widget<PopupBubble>(bubble);
    expect(panel.color, ink);
    expect(panel.radius, BorderRadius.circular(12));
    expect(tester.getTopLeft(bubble).dx, tester.getTopRight(trigger).dx + 12);
    expect(tester.renderObject<RenderDiv>(find.byWidget(panel.child)).committedResolvedStyle.box.bgColor, isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(bubble, findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('显式提示样式不补默认背景、圆角或内边距，缺少底色时不画箭头', (tester) async {
    for (final style in const <Style>[.new(bgColor: .new(0xff123456)), .new()]) {
      final key = GlobalKey<PopupState>();
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: Tooltip(message: '复制', popupKey: key, arrow: true, transition: null, style: style, child: target),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      expect(message, findsOneWidget);
      if (style.bgColor != null) {
        final panel = tester.widget<PopupBubble>(bubble);
        expect(panel.radius, BorderRadius.zero);
        expect((panel.child as Div).style?.padding, isNull);
      } else {
        expect(bubble, findsNothing);
      }
    }
  });

  testWidgets('纯文字提示仅启用长按时，鼠标掠入和轻触面板都不应永久取消倒计时', (tester) async {
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Tooltip(message: '复制', popupKey: key, triggers: {.longPress}, transition: null, child: target),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final hover in [true, false]) {
      await tester.longPressAt(tester.getCenter(trigger));
      await tester.pump();
      final point = tester.getCenter(message);
      if (hover) {
        await mouse.moveTo(point);
        await mouse.moveTo(Offset.zero);
      } else {
        await tester.tapAt(point);
      }
      await tester.pump(const Duration(seconds: 1));
      expect(key.currentState!.isOpen, isTrue);
      await tester.pump(const Duration(seconds: 2));
      expect(key.currentState!.isOpen, isFalse);
    }
  });

  testWidgets('两侧不足时不压成单字列，指定宽度与自定义内容不跟随文字收窄', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(240, 360);
    addTearDown(tester.view.reset);
    const text = '文档已成功保存到桌面，请前往目标文件夹查看。';
    Future<Rect> show({required double width, Style? style, Object message = text}) async {
      final key = GlobalKey<PopupState>();
      await tester.pumpWidget(
        ElTestApp(
          home: Center(
            child: Tooltip(
              popupKey: key,
              placement: .right,
              transition: null,
              message: message,
              style: style,
              child: SizedBox(width: width, height: 40),
            ),
          ),
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      return key.currentState!.geometry!.panelRect;
    }

    expect((await show(width: 40)).width, 84);
    final above = await show(width: 200);
    expect(above.width, 224);
    expect(above.bottom, 152, reason: '两侧都不足时气泡改到目标上方，保留间距');
    expect((await show(width: 40, style: Style(width: 180))).width, 180);
    expect((await show(width: 40, message: SizedBox(width: 170, height: 24))).width, 180);
    tester.view.physicalSize = Size(240, 96);
    expect((await show(width: 40)).width, 224, reason: '侧边折行已超高时应恢复整屏宽度');
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('空触发集合只允许手动开闭，自定义外壳接收组件内容', (tester) async {
    final key = GlobalKey<PopupState>();
    const content = SizedBox.square(dimension: 32);
    await tester.pumpWidget(
      ElTestApp(
        home: Center(
          child: Tooltip(
            popupKey: key,
            triggers: const {},
            transition: null,
            arrow: true,
            message: content,
            popupBuilder: (_, child) => Padding(padding: const .all(8), child: child),
            child: target,
          ),
        ),
      ),
    );
    await tester.longPressAt(tester.getCenter(trigger));
    await tester.pump();
    expect(find.byWidget(content), findsNothing);
    key.currentState!.open();
    await tester.pump();
    expect(bubble, findsNothing);
    expect(
      tester.getSize(find.ancestor(of: find.byWidget(content), matching: find.byType(Padding)).first),
      const Size.square(48),
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byWidget(content), findsOneWidget);
    key.currentState!.toggle();
    await tester.pump();
    expect(find.byWidget(content), findsNothing);
  });
}
