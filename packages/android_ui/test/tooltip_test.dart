import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupBubble, Tooltip;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as flutter show Align, SingleChildScrollView, Transform;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('悬停延迟显示 M2 无箭头提示，移走关闭，读屏名称保留', (tester) async {
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTooltip(
          message: '分享文件',
          child: AndroidIconButton(icon: Icons.share, onTap: (_) {}),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(AndroidIconButton)));
    await tester.pump(Duration(milliseconds: 499));
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '分享文件'), findsNothing);
    await tester.pump(Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    final panel = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == Color(0xe6616161));
    expect(panel, findsOneWidget);
    expect(find.byType(PopupBubble), findsNothing);
    expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, '分享文件');
    await mouse.moveTo(Offset.zero);
    await tester.pump(Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });

  for (final drawer in [false, true]) {
    testWidgets('${drawer ? '抽屉' : '对话框'}内聚焦按钮悬停提示，Escape 先关闭提示再退出宿主', (tester) async {
      final origin = GlobalKey();
      final tip = GlobalKey<PopupState>();
      final button = FocusNode();
      addTearDown(button.dispose);
      await tester.pumpWidget(AndroidTestHost.build(SizedBox(key: origin)));
      final content = AndroidTooltip(
        message: '显示详情',
        popupKey: tip,
        child: AndroidButton(focusNode: button, onTap: (_) {}, child: '详情'),
      );
      final context = origin.currentContext!;
      final result = drawer
          ? AndroidDrawer.show<void>(context, child: Center(child: content))
          : AndroidDialog.show<void>(context, builder: (_) => AndroidDialog(child: content));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(button.hasPrimaryFocus, isTrue);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(AndroidButton)));
      await tester.pump(Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(tip.currentState!.isOpen, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tip.currentState?.isOpen, isFalse);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(button.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tip.currentState, isNull);
      await result;
    }, variant: TargetPlatformVariant.only(.windows));
  }

  testWidgets('菜单内悬停提示不夺焦，Escape 逐层退出提示、菜单、对话框', (tester) async {
    final origin = GlobalKey();
    final menu = GlobalKey<PopupState>();
    final tip = GlobalKey<PopupState>();
    const anchor = SizedBox.square(dimension: 64);
    await tester.pumpWidget(AndroidTestHost.build(SizedBox(key: origin)));
    final result = AndroidDialog.show<void>(
      origin.currentContext!,
      builder: (_) => AndroidDialog(
        child: AndroidPopupMenu(
          popupKey: menu,
          builder: (_) => AndroidTooltip(popupKey: tip, message: '保留原件', child: anchor),
          child: AndroidButton(child: '导出'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    menu.currentState!.open();
    await tester.pumpAndSettle();
    final focus = FocusManager.instance.primaryFocus!;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byWidget(anchor)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(tip.currentState!.isOpen, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(tip.currentState?.isOpen, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tip.currentState?.isOpen, isFalse);
    expect(menu.currentState?.isOpen, isTrue);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu.currentState?.isOpen, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu.currentState, isNull);
    await result;
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('已打开的提示不拦截后来出现的菜单或路由，退回以后才接管 Escape', (tester) async {
    final menu = GlobalKey<PopupState>();
    final tip = GlobalKey<PopupState>();
    const anchor = SizedBox.square(dimension: 64);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Row(
          mainAxisSize: .min,
          children: [
            AndroidTooltip(popupKey: tip, message: '恢复副本', triggers: const {.longPress}, child: anchor),
            AndroidPopupMenu(
              popupKey: menu,
              builder: (_) => const SizedBox.square(dimension: 100),
              child: AndroidButton(child: '更多'),
            ),
          ],
        ),
      ),
    );
    await tester.longPress(find.byWidget(anchor));
    await tester.pumpAndSettle();
    menu.currentState!.open();
    await tester.pumpAndSettle();
    expect(menu.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu.currentState!.isOpen, isFalse);
    expect(tip.currentState!.isOpen, isTrue);
    final result = AndroidDialog.show<void>(
      tip.currentContext!,
      builder: (_) => AndroidDialog(child: AndroidButton(child: '确认')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AndroidDialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(AndroidDialog), findsNothing);
    await result;
    expect(tip.currentState!.isOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tip.currentState!.isOpen, isFalse);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('触屏长按后鼠标可接管提示，拖出再松开按离开延时关闭，不误触按钮', (tester) async {
    final key = GlobalKey<PopupState>();
    var taps = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidTooltip(
          popupKey: key,
          message: '复制链接',
          child: AndroidButton(child: '复制', onTap: (_) => taps++),
        ),
      ),
    );
    await tester.longPress(find.byType(AndroidButton));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final panel = key.currentState!.geometry!.panelRect.center;
    await mouse.moveTo(panel);
    await tester.pump(Duration(seconds: 4));
    expect(key.currentState!.isOpen, isTrue);
    await mouse.down(panel);
    await mouse.moveTo(Offset.zero);
    await tester.pump(Duration(seconds: 1));
    expect(key.currentState!.isOpen, isTrue);
    await mouse.up();
    await tester.pump(Duration(milliseconds: 99));
    expect(key.currentState!.isOpen, isTrue);
    await tester.pump(Duration(milliseconds: 1));
    expect(key.currentState!.isOpen, isFalse);
    await tester.pumpAndSettle();
    expect(taps, 0);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('横向气泡在窄屏大字下翻到有空间的一侧，RTL 跟随目标，展宽后恢复品牌上限', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final rtl in [false, true]) {
      final key = GlobalKey<PopupState>();
      tester.view.physicalSize = Size(320, 380);
      await tester.pumpWidget(
        AndroidTestHost.build(
          flutter.Align(
            alignment: AlignmentDirectional.centerStart,
            child: AndroidTooltip(
              popupKey: key,
              placement: rtl ? .rightEnd : .leftStart,
              arrow: true,
              message: '复制当前文件链接，可通过 Ctrl+C 复制。',
              child: AndroidIconButton(icon: Icons.share, onTap: (_) {}),
            ),
          ),
          direction: rtl ? .rtl : .ltr,
        ),
      );
      key.currentState!.open();
      await tester.pumpAndSettle();
      final geometry = key.currentState!.geometry!;
      final panel = geometry.panelRect;
      final anchor = geometry.anchorRect;
      expect(geometry.direction, rtl ? AxisDirection.left : AxisDirection.right);
      expect(rtl ? anchor.left - panel.right : panel.left - anchor.right, 8);
      expect(rtl ? panel.left : 320 - panel.right, 8);
      expect(panel.height, greaterThan(42), reason: '大字需自然换行');
      expect(Directionality.of(tester.element(find.byType(PopupBubble))), rtl ? TextDirection.rtl : TextDirection.ltr);
      tester.view.physicalSize = Size(520, 380);
      await tester.pumpAndSettle();
      expect(key.currentState!.geometry!.panelRect.width, 280);
    }
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('极窄栏两侧放不下文字时改为垂直避让，目标移除后不留悬停气泡', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(180, 380);
    addTearDown(tester.view.reset);
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        flutter.Align(
          alignment: .topCenter,
          child: AndroidTooltip(
            popupKey: key,
            message: '复制当前文件链接',
            placement: .right,
            arrow: true,
            child: AndroidIconButton(icon: Icons.share, onTap: (_) {}),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(AndroidIconButton)));
    await tester.pump(Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    final geometry = key.currentState!.geometry!;
    expect(geometry.direction, AxisDirection.down);
    expect(geometry.panelRect.top, geometry.anchorRect.bottom + 8);
    expect(geometry.arrowTarget.dy, 0);
    await tester.pumpWidget(AndroidTestHost.build(SizedBox()));
    await tester.pump(Duration(seconds: 1));
    expect(find.byType(PopupBubble), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('暗色工具栏的默认提示不透出浅色图标，保留调用者指定的透明度', (tester) async {
    for (final color in [null, const Color(0x80616161)]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          AndroidTooltip(
            message: '共享',
            style: .new(bgColor: color),
            child: const SizedBox.square(dimension: 48),
          ),
          brightness: .dark,
        ),
      );
      expect(tester.widget<Tooltip>(find.byType(Tooltip)).style!.bgColor, color ?? const Color(0xff616161));
    }
  });

  testWidgets('半透明气泡按实际衬底选择可读前景，而不是按色相亮度二分', (tester) async {
    const bg = Color(0xe6a07038);
    for (final base in [const Color(0xffffffff), const Color(0xff121212)]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: .new(bgColor: base, vars: {Tokens.currentBgColor: base}),
            child: const AndroidTooltip(
              message: '权限设置',
              style: .new(bgColor: bg),
              child: SizedBox.square(dimension: 48),
            ),
          ),
        ),
      );
      final ink = tester.widget<Tooltip>(find.byType(Tooltip)).style!.color!;
      final a = ink.computeLuminance() + .05;
      final b = Color.alphaBlend(bg, base).computeLuminance() + .05;
      expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5), reason: '底色 $base 前景 $ink');
    }
  });

  testWidgets('长按提示在缩放的 RTL 横纵视口间滚动，同帧隐藏与恢复，离屏不重置计时', (tester) async {
    final key = GlobalKey<PopupState>();
    final x = ScrollController();
    final y = GlobalKey<ScrollState>();
    addTearDown(x.dispose);
    final target = AndroidTooltip(
      popupKey: key,
      message: '分享链接',
      arrow: true,
      child: AndroidButton(child: '分享', onTap: (_) => fail('长按不能触发按钮')),
    );
    final row = flutter.SingleChildScrollView(
      controller: x,
      scrollDirection: .horizontal,
      child: Row(
        children: [
          SizedBox(width: 180, child: Center(child: target)),
          SizedBox(width: 900),
        ],
      ),
    );
    await tester.pumpWidget(
      AndroidTestHost.build(
        flutter.Transform.scale(
          scale: 1.25,
          child: SizedBox(
            width: 180,
            height: 144,
            child: Scroll(
              key: y,
              children: [
                Column(
                  children: [
                    SizedBox(height: 52),
                    SizedBox(height: 48, child: row),
                    SizedBox(height: 900),
                  ],
                ),
              ],
            ),
          ),
        ),
        direction: .rtl,
      ),
    );
    final bubble = find.byType(PopupBubble);
    await tester.longPress(find.byType(AndroidButton));
    await tester.pumpAndSettle();
    expect(bubble, findsOneWidget);
    final first = key.currentState!.geometry!;

    x.jumpTo(210);
    await tester.pump();
    expect(bubble, findsNothing);
    y.currentState!.jumpTo(160);
    await tester.pump();
    x.jumpTo(0);
    await tester.pump();
    expect(bubble, findsNothing, reason: '内层目标已回到水平范围，外层仍然裁剪');
    y.currentState!.jumpTo(0);
    await tester.pump();
    expect(bubble, findsOneWidget);
    expect(key.currentState!.geometry, first);

    y.currentState!.jumpTo(160);
    await tester.pump();
    await tester.pump(Duration(seconds: 3));
    await tester.pumpAndSettle();
    y.currentState!.jumpTo(0);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    expect(bubble, findsNothing);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('局部浅色气泡自动选择黑色前景，实例前景覆盖祖先的推断', (tester) async {
    for (final custom in [false, true]) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          Div(
            style: const .new(
              vars: {Tokens.tooltip: TooltipThemeData(style: .new(bgColor: .new(0xffffffff)))},
            ),
            child: AndroidTooltip(
              message: '打开',
              style: custom ? const Style(color: .new(0xff174188)) : null,
              child: const SizedBox.square(dimension: 48),
            ),
          ),
          brightness: .dark,
        ),
      );
      final surface = tester.widget<Tooltip>(find.byType(Tooltip)).style!;
      expect(surface.bgColor, const Color(0xffffffff));
      expect(surface.color, Color(custom ? 0xff174188 : 0xff000000));
      expect(surface.iconColor, surface.color);
    }
  });

  testWidgets('长按不触发按钮点击，Escape 关闭；手动提示支持主题箭头', (tester) async {
    var taps = 0;
    final key = GlobalKey<PopupState>();
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(vars: {Tokens.tooltip: TooltipThemeData(arrow: true)}),
          child: AndroidTooltip(
            message: '下载副本',
            popupKey: key,
            child: AndroidIconButton(icon: Icons.download, onTap: (_) => taps++),
          ),
        ),
      ),
    );
    await tester.longPress(find.byType(AndroidIconButton));
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(key.currentState!.isOpen, isTrue);
    expect(find.byType(PopupBubble), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isFalse);
    key.currentState!.open();
    await tester.pumpAndSettle();
    expect(key.currentState!.isOpen, isTrue);
    await tester.pumpWidget(SizedBox());
    await tester.pumpAndSettle();
    expect(find.byType(PopupBubble), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
