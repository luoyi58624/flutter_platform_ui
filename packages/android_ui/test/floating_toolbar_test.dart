import 'package:android_ui/src/core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final more = find.byKey(ValueKey('floating-toolbar-more'));
  final bar = find.byKey(ValueKey('floating-toolbar-bar'));
  final panel = find.byKey(ValueKey('floating-toolbar-overflow'));
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);
  Finder row(String value) => find
      .ancestor(
        of: label(value),
        matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
      )
      .first;

  Widget scene({
    Brightness brightness = .light,
    TextDirection direction = .ltr,
    VoidCallback? outside,
    int count = 3,
  }) => AndroidTestHost.build(
    Stack(
      fit: .expand,
      children: [
        Div(event: .new(onTap: (_) => outside?.call())),
        Center(
          child: SizedBox(
            width: 180,
            child: FloatingToolbar(
              items: [
                MenuItem(title: 'Copy', onPressed: () {}),
                for (var i = 0; i < count; i++) MenuItem(title: 'Long action $i', onPressed: () {}),
              ],
            ),
          ),
        ),
      ],
    ),
    brightness: brightness,
    direction: direction,
  );

  testWidgets('旧版卡面、字号和明暗交互色；更多行不被普通 M2 菜单污染', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(scene(brightness: dark ? .dark : .light));
      final surface = tester.widget<Div>(find.descendant(of: bar, matching: find.byType(Div)).first).style!;
      expect(surface.bgColor, dark ? Color(0xe82c2c2c) : Color(0xeafdfdfd));
      expect(surface.borderRadius, BorderRadius.circular(10));
      expect(surface.backdropFilter!.blur, 13);
      expect(surface.boxShadow, AndroidShadow.menu);
      expect((surface.fontSize, surface.fontWeight), (14, FontWeight.w600));
      expect(tester.getSize(bar).height, 42);
      final action = tester.widget<Div>(row('Copy')).style!;
      expect(action.onHover!.bgColor, dark ? Color(0x14ffffff) : Color(0x0f000000));
      expect(action.onTap!.bgColor, dark ? Color(0x24ffffff) : Color(0x1a000000));
      expect(action.onDisabled!.opacity, .36);
      await tester.tap(more);
      await tester.pumpAndSettle();
      final menu = tester.widget<Menu>(find.descendant(of: panel, matching: find.byType(Menu)));
      expect(menu.style.style!.boxShadow, AndroidShadow.menu);
      expect(menu.style.itemStyle!.fontSize, 14);
      expect(tester.getSize(row('Long action 1')).height, 42);
      expect(tester.widget<Div>(row('Long action 0')).style!.fontWeight, FontWeight.w600);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Android 缩栏滑选策略；iOS/桌面保留主栏，外部首击穿透且 115ms 收起', (tester) async {
    var outside = 0;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(scene(direction: .rtl, outside: () => outside++));
    final original = tester.getRect(bar);
    final nativeAndroid = !kIsWeb && defaultTargetPlatform == .android;
    final moreSemantics = find
        .ancestor(
          of: more,
          matching: find.byElementPredicate(
            (e) => e is DivElement && e.renderObject.semantics?.properties.expanded != null,
          ),
        )
        .first;
    expect(tester.renderObject<RenderDiv>(moreSemantics).semantics!.properties.expanded, false);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(tester.getRect(bar).width / original.width, closeTo(nativeAndroid ? .9 : 1, .001));
    final menu = tester.widget<Menu>(find.descendant(of: panel, matching: find.byType(Menu)));
    expect(menu.touchSelection, nativeAndroid);
    expect(tester.renderObject<RenderDiv>(moreSemantics).semantics!.properties.expanded, true);
    await tester.tapAt(Offset(2, 2));
    await tester.pump();
    expect(outside, nativeAndroid ? 0 : 1);
    await tester.pump(Duration(milliseconds: nativeAndroid ? 181 : 116));
    await tester.pump();
    expect(panel, findsNothing);
    expect(tester.getRect(bar), original);
    semantics.dispose();
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.windows}));

  testWidgets('祖先与局部外观按层合并，禁用项不执行，分隔线不占按钮宽度', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: .new(vars: {Tokens.floatingToolbar: Style(fontSize: 18, borderRadius: .circular(16))}),
          child: FloatingToolbar(
            style: .new(borderRadius: .circular(12)),
            actionStyle: Style(fontWeight: .w700),
            items: [
              MenuItem(title: 'Copy', disabled: true, onPressed: () => calls++),
              MenuItem.divider(),
              MenuItem(title: 'Paste', onPressed: () => calls++),
            ],
          ),
        ),
      ),
    );
    final surface = tester.widget<Div>(find.ancestor(of: row('Paste'), matching: find.byType(Div)).first).style!;
    final action = tester.widget<Div>(row('Paste')).style!;
    expect(surface.borderRadius, BorderRadius.circular(12));
    expect((action.fontSize, action.fontWeight), (18, FontWeight.w700));
    // Flutter 的 Ahem 字体和设备字体字宽不同；两个操作各留 12×2，分隔线仅占 1。
    final textWidth = tester.getSize(label('Copy')).width + tester.getSize(label('Paste')).width;
    expect(tester.getSize(find.byType(FloatingToolbar)).width, closeTo(textWidth + 2 * 24 + 1, .001));
    await tester.tapAt(tester.getCenter(label('Copy')));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(label('Paste'));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('窄屏 RTL 长菜单避开安全区与键盘，末项可滚入且卸载时清理浮层', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(320, 640);
    tester.view.padding = FakeViewPadding(top: 24);
    tester.view.viewInsets = FakeViewPadding(bottom: 160);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(scene(direction: .rtl, count: 18));
    await tester.tap(more);
    await tester.pumpAndSettle();
    final bounds = tester.getRect(panel);
    expect(bounds.left, greaterThanOrEqualTo(8));
    expect(bounds.right, lessThanOrEqualTo(312));
    expect(bounds.top, greaterThanOrEqualTo(32));
    expect(bounds.bottom, lessThanOrEqualTo(472));
    final scroll = tester.state<ScrollState>(find.descendant(of: panel, matching: find.byType(Scroll)));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(label('Long action 17').hitTestable(), findsOneWidget);
    await tester.pumpWidget(AndroidTestHost.build(Div()));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
}
