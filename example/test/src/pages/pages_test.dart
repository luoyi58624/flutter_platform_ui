import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart' show PlatformMenuStyle;
import 'package:example/main.dart';
import 'package:example/src/pages/selection.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerScrollEvent, kSecondaryMouseButton;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const virtualHint = '全选只会选中当前可见的段落。继续滚动时，新出现的段落也会被选中。';
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> open(WidgetTester tester, String name) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await ScrollScope.reveal(tester.element(label(name)));
    await tester.tap(label(name));
    await tester.pumpAndSettle();
  }

  testWidgets('首页进入按钮示例，操作计数器后可返回首页', (tester) async {
    await open(tester, '按钮');
    expect(tester.widget<Button>(label('减一')).disabled, isTrue);
    await tester.tap(label('加一'));
    await tester.pump();
    expect(label('1'), findsOneWidget);
    await tester.tap(label('减一'));
    await tester.pump();
    expect(label('0'), findsOneWidget);
    await tester.tap(label('加一'));
    await tester.pump();
    await tester.tap(label('重置'));
    await tester.pump();
    expect(label('0'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  });

  testWidgets('按钮示例连续点击加一后仍显示按压和悬停色，移开恢复蓝底', (tester) async {
    await open(tester, '按钮');
    final add = label('加一');
    final center = tester.getCenter(add);
    Color? background() => tester.renderObject<RenderDiv>(add).committedResolvedStyle.box.bgColor;
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(center);
    await tester.pumpAndSettle();
    expect(background(), const Color(0xff174fcd));
    for (var count = 1; count <= 2; count++) {
      await mouse.down(center);
      await tester.pumpAndSettle();
      expect(background(), const Color(0xff133fa4));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(label('$count'), findsOneWidget);
      expect(background(), const Color(0xff174fcd));
    }
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(background(), const Color(0xff2861dd));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('只有设置 starting 的新消息上移淡入，标为已读不重播入场', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    await open(tester, 'Style 过渡');
    await tester.tap(label('接收新消息'));
    await tester.pump();

    final notices = find.byKey(const ValueKey(1));
    expect(notices, findsNWidgets(2));
    final plain = tester.renderObject<RenderDiv>(notices.first);
    final animated = tester.renderObject<RenderDiv>(notices.last);
    double? opacity() => animated.committedResolvedStyle.box.opacity;
    double offsetY() => animated.committedResolvedStyle.box.transform!.toMatrix4().getTranslation().y;
    expect(plain.committedResolvedStyle.box.opacity, 1);
    expect(opacity(), 0);
    expect(offsetY(), 20);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    expect(opacity(), inExclusiveRange(0, 1));
    expect(offsetY(), inExclusiveRange(0, 20));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(offsetY(), 0);

    final unreadColor = animated.committedResolvedStyle.box.bgColor;
    await tester.tap(label('标为已读'));
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(notices.last), same(animated));
    expect(opacity(), 1);
    expect(offsetY(), 0);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    final changingColor = animated.committedResolvedStyle.box.bgColor;
    await tester.pumpAndSettle();
    expect(label('已读'), findsNWidgets(2));
    final readColor = animated.committedResolvedStyle.box.bgColor;
    expect(readColor, isNot(unreadColor));
    expect(changingColor, isNot(anyOf(unreadColor, readColor)));
  });

  final panel = find.byKey(const .new('floating-panel'));
  for (final (host, show, close) in [('OverlayEntry', '插入色块', '点击移除'), ('showGeneralDialog', '打开弹窗', '关闭弹窗')]) {
    testWidgets('$host 用 starting 从上方淡入，点击后原地淡出再移除', (tester) async {
      await open(tester, 'Style 过渡');
      await tester.tap(label(show));
      await tester.pump();
      final node = tester.element<DivElement>(panel);
      double opacity() => node.currentStyle.box.opacity!;
      double top() => tester.getTopLeft(label(close)).dy;
      final start = top();
      expect(opacity(), 0);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
      expect(opacity(), inExclusiveRange(0, 1));
      expect(top(), inExclusiveRange(start, start + 36));
      await tester.pumpAndSettle();
      expect(opacity(), 1);
      expect(top(), closeTo(start + 36, .001));

      await tester.tap(label(close));
      await tester.pump();
      await tester.pump(const .new(milliseconds: 120));
      expect(panel, findsOneWidget);
      expect(opacity(), inExclusiveRange(0, 1));
      expect(top(), closeTo(start + 36, .001));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(label('插入色块').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('OverlayEntry 入场中点击立即停止移动，重新插入后离开页面不残留', (tester) async {
    await open(tester, 'Style 过渡');
    await tester.tap(label('插入色块'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 90));
    final node = tester.element<DivElement>(panel);
    final frame = node.currentStyle.box;
    expect(frame.opacity, inExclusiveRange(0, 1));
    await tester.tap(label('点击移除'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 120));
    expect(node.currentStyle.box.transform, frame.transform);
    expect(node.currentStyle.box.opacity, inExclusiveRange(0, frame.opacity!));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);

    await tester.tap(label('插入色块'));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.tap(find.byKey(const .new('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
    expect(panel, findsNothing);
  });

  testWidgets('showGeneralDialog 遮罩与面板同步渐变，点击遮罩或中途返回都不会提前变亮', (tester) async {
    await open(tester, 'Style 过渡');
    for (final barrier in [true, false]) {
      await tester.tap(label('打开弹窗'));
      await tester.pump();
      final node = tester.element<DivElement>(panel);
      final scrim = node.div.element;
      final fullAlpha = scrim.targetStyle.box.bgColor!.a;
      double alpha() => scrim.currentStyle.box.bgColor!.a;

      void expectInSync() {
        final opacity = node.currentStyle.box.opacity!;
        expect(opacity, inExclusiveRange(0, 1));
        expect(alpha() / fullAlpha, closeTo(opacity, .01), reason: '遮罩剩余深度应与面板不透明度一致');
      }

      expect(alpha(), 0);
      await tester.pump(const .new(milliseconds: 100));
      expectInSync();
      if (barrier) {
        await tester.pumpAndSettle();
        expect(alpha(), fullAlpha);
        await tester.tapAt(const .new(12, 12));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const .new(milliseconds: 60));
        expectInSync();
      }
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(label('打开弹窗').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('菜单页右键后悬停展开四级菜单，选择应用后关闭整组', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 720);
    addTearDown(tester.view.reset);
    await open(tester, '右键菜单');
    const point = Offset(120, 110);
    await tester.tapAt(point, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
    await tester.tapAt(point, kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    final delay = tester.widget<Menu>(find.byType(Menu)).hoverIntent.openDelay;
    for (final title in ['打开方式', '更多应用', '设计工具']) {
      await mouse.moveTo(tester.getCenter(label(title)));
      await tester.pump(delay);
      await tester.pumpAndSettle();
    }
    expect(find.byType(Menu), findsNWidgets(4));
    expect(label('Visual Studio Code'), findsOneWidget);
    await tester.tap(label('Figma'));
    await tester.pumpAndSettle();
    expect(find.byType(Menu), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('手机长按文件菜单，子菜单沿用触屏样式并能在窄屏内选择', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    addTearDown(tester.view.reset);
    await open(tester, '右键菜单');
    await tester.longPressAt(Offset(280, 120));
    await tester.pumpAndSettle();
    final panels = find.byType(Menu);
    expect(tester.widget<Menu>(panels).style, PlatformMenuStyle.mobile);
    expect(label(Shortcut.copy.label), findsNothing);
    final original = tester.getRect(panels);
    final opener = tester.element(label('打开方式'));
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    expect(panels, findsNWidgets(2));
    expect(tester.widget<Menu>(panels.last).style, PlatformMenuStyle.mobile);
    final rect = tester.getRect(panels.last);
    expect(rect.width, original.width);
    expect(tester.element(label('打开方式')), same(opener));
    expect(tester.getCenter(label('打开方式')).dy, lessThan(tester.getCenter(label('Sketch')).dy));
    expect(rect.left, greaterThanOrEqualTo(12));
    expect(rect.right, lessThanOrEqualTo(308));
    for (final title in ['更多应用', '设计工具']) {
      await tester.tap(label(title));
      await tester.pumpAndSettle();
    }
    expect(panels, findsNWidgets(4));
    expect(label('Figma').hitTestable(), findsOneWidget);
    for (final title in ['设计工具', '更多应用']) {
      await tester.tap(label(title));
      await tester.pumpAndSettle();
    }
    expect(panels, findsNWidgets(2));
    expect(tester.getRect(panels.last), rect);
    await tester.tap(label('打开方式'));
    await tester.pumpAndSettle();
    expect(panels, findsOneWidget);
    expect(tester.getRect(panels), original);
    for (final title in ['打开方式', '更多应用', '浏览器', 'Safari']) {
      await tester.tap(label(title));
      await tester.pumpAndSettle();
    }
    expect(panels, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('跨段拖选同步字数，全文选择包含离屏段落但不包含导航栏', (tester) async {
    final article = await tester.runAsync(SelectionPage.loadArticle);
    await open(tester, '长文本选中');
    expect(label(virtualHint), findsNothing);
    final controller = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    final paragraphs = find.descendant(of: find.byType(DocsSelection), matching: find.byType(Text));
    expect(tester.getSize(find.byType(Scroll)).width, 800);
    expect(tester.getRect(paragraphs.first).center.dx, 400);
    final drag = await tester.startGesture(
      tester.getTopLeft(paragraphs.first) + const Offset(2, 12),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(tester.getCenter(paragraphs.at(1)));
    await drag.up();
    await tester.pumpAndSettle();
    final selected = controller.text!;
    expect(selected, contains('六点四十'));
    expect(selected, contains('我买的是'));
    expect(label('已选 ${selected.characters.length} 个字符'), findsOneWidget);
    controller.selectAll();
    await tester.pumpAndSettle();
    final text = controller.text!;
    expect(text, article!.join('\n'));
    expect(label('已选 100000 个字符'), findsOneWidget);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await controller.copy();
    expect(copied, text);
    final top = tester.getTopLeft(paragraphs.first).dy;
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(8, 320), scrollDelta: Offset(0, 220)));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(paragraphs.first).dy, lessThan(top));
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('虚拟列表按需构建，全选随滚动扩展并保留离屏段落', (tester) async {
    await tester.runAsync(SelectionPage.loadArticle);
    await open(tester, '虚拟滚动 - 文本选中');
    expect(label(virtualHint), findsOneWidget);
    final controller = tester.widget<DocsSelection>(find.byType(DocsSelection)).controller!;
    expect(find.byType(Text).evaluate().length, lessThan(20));
    controller.selectAll();
    await tester.pumpAndSettle();
    final initial = controller.text!;
    expect(initial, isNot(contains(virtualHint)));
    expect(initial, contains('早上六点四十'));
    expect(initial.length, lessThan(100000));
    await tester.sendEventToBinding(const PointerScrollEvent(position: Offset(790, 320), scrollDelta: Offset(0, 460)));
    await tester.pumpAndSettle();
    expect(controller.text, startsWith(initial));
    expect(controller.text!.length, greaterThan(initial.length));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
