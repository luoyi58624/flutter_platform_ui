import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, Scaffold;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final origin = GlobalKey();
  final message = find.byType(AndroidMessage);
  Finder text(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);
  Finder getSurface() => find.descendant(of: message, matching: find.byType(Div)).first;

  Future<BuildContext> mount(
    WidgetTester tester, {
    Widget? footer,
    Style? style,
    Brightness brightness = .light,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Scaffold(
          footer: footer,
          body: SizedBox.expand(key: origin),
        ),
        style: style,
        brightness: brightness,
      ),
    );
    await tester.pump();
    return origin.currentContext!;
  }

  testWidgets('默认 48 高/4 圆角/6 海拔，语义类型与暗色背景正确，读屏播报且关闭可操作', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final dark in [false, true]) {
      final context = await mount(tester, brightness: dark ? .dark : .light);
      for (final type in <ThemeType?>[null, .primary, .info, .success, .warning, .error]) {
        final notice = AndroidMessage.show(context, '已保存', type: type, duration: Duration.zero, showClose: true);
        await tester.pumpAndSettle();
        final surface = tester.widget<Div>(getSurface()).style!;
        final vars = Div.of(tester.element(text('已保存')));
        expect(tester.getSize(message), Size(344, 48));
        expect(surface.bgColor, type == null ? Color(dark ? 0xffe0e0e0 : 0xff323232) : vars.getColor(type));
        if (type == null) expect(surface.color, Color(dark ? 0xff000000 : 0xffffffff));
        expect(surface.iconColor, surface.color);
        expect(surface.boxShadow, AndroidShadow.elevation(6));
        expect(surface.borderRadius, BorderRadius.circular(4));
        expect(find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion), findsOneWidget);
        final close = find.byElementPredicate(
          (e) => e is DivElement && e.renderObject.semantics?.properties.label == '关闭消息',
        );
        expect(tester.getSize(close), const Size.square(48));
        await tester.tapAt(tester.getCenter(close) + const Offset(17, 0));
        await tester.pumpAndSettle();
        await notice.closed;
      }
    }
    semantics.dispose();
  });

  testWidgets('根浮层继承公共透明主题，零海拔与实例前景优先', (tester) async {
    final context = await mount(
      tester,
      style: .new(
        vars: {Tokens.message: Style(bgColor: .new(0x80000000), borderRadius: .circular(12), boxShadow: [])},
      ),
    );
    final notice = AndroidMessage.show(
      context,
      '自定义',
      duration: Duration.zero,
      style: .new(color: .new(0xffabcdef)),
    );
    await tester.pumpAndSettle();
    final surface = tester.widget<Div>(getSurface()).style!;
    final vars = Div.of(tester.element(text('自定义')));
    expect(vars.currentBgColor, Color.alphaBlend(Color(0x80000000), Color(0xfff5f5f5)));
    expect(vars.currentColor, Color(0xffabcdef));
    expect(surface.boxShadow, isEmpty);
    expect(surface.borderRadius, BorderRadius.circular(12));
    final closing = notice.close();
    await tester.pumpAndSettle();
    await closing;
  });

  testWidgets('底栏、键盘与安全区取最大避让，多行内容自然增高且最大宽 560', (tester) async {
    final height = ValueNotifier(56.0);
    addTearDown(height.dispose);
    final context = await mount(
      tester,
      footer: ValueListenableBuilder(
        valueListenable: height,
        builder: (_, height, _) => SizedBox(height: height),
      ),
    );
    tester.view.padding = FakeViewPadding(bottom: 24);
    final notice = AndroidMessage.show(context, '第一行\n第二行', duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(tester.getSize(message), Size(344, 68));
    expect(tester.getBottomLeft(message).dy, 656);
    tester.view.viewInsets = FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(message).dy, 412);
    height.value = 400;
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(message).dy, 312);
    tester.view.viewInsets = FakeViewPadding();
    tester.view.physicalSize = Size(900, 720);
    await tester.pumpAndSettle();
    expect(tester.getSize(message).width, 560);
    final closing = notice.close();
    await tester.pumpAndSettle();
    await closing;
    expect(tester.takeException(), isNull);
  });

  testWidgets('轻提示和消息共存：避开多行、底栏和键盘，替换中为较高面板留位', (tester) async {
    final context = await mount(tester, footer: const SizedBox(height: 64));
    final toast = find.byType(AndroidToast);
    final hint = AndroidToast.show(context, '收藏成功', duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(toast).dy, 720 - 64);
    final tall = AndroidMessage.show(context, '第一行\n第二行\n第三行', duration: Duration.zero);
    await tester.pumpAndSettle();
    final highEdge = tester.getTopLeft(message).dy;
    expect(tester.getBottomLeft(toast).dy, highEdge);

    final short = AndroidMessage.show(context, '已保存', duration: Duration.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(tall.isClosed, isFalse);
    expect(tester.getBottomLeft(toast).dy, highEdge);
    await tester.pumpAndSettle();
    expect(tall.isClosed, isTrue);
    expect(tester.getBottomLeft(toast).dy, tester.getTopLeft(message).dy);
    expect(tester.getBottomLeft(toast).dy, greaterThan(highEdge));
    // 键盘与底栏是同一条基准线，不应在第一帧重复避让或穿过操作区。
    for (final height in [310.0, 0.0, 310.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump();
      expect(tester.getBottomLeft(toast).dy, tester.getTopLeft(message).dy);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(toast).dy, tester.getTopLeft(message).dy);
    }
    short.close();
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(toast).dy, 410);
    expect(hint.isClosing, isFalse);
    hint.close();
    await tester.pumpAndSettle();
  });

  testWidgets('内嵌 Overlay 独立占位，指定顶部位置的提示不随底部消息漂移', (tester) async {
    final origin = GlobalKey();
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 320,
          height: 440,
          child: Overlay(
            initialEntries: [OverlayEntry(builder: (_) => SizedBox.expand(key: origin))],
          ),
        ),
        direction: .rtl,
      ),
    );
    final context = origin.currentContext!;
    final local = AndroidMessage.show(context, '局部', duration: Duration.zero, rootOverlay: false);
    final hint = AndroidToast.show(context, '根提示', duration: Duration.zero);
    final toast = find.byType(AndroidToast);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(toast).dy, tester.getSize(find.byType(Overlay).first).height);
    final top = AndroidToast.show(
      context,
      '左上角',
      duration: Duration.zero,
      style: const .new(vars: {Tokens.toastAlignment: AlignmentDirectional.topEnd}),
    );
    await tester.pumpAndSettle();
    expect(hint.isClosed, isTrue);
    final before = tester.getRect(toast);
    expect(before.topLeft, const Offset(24, 0));
    final global = AndroidMessage.show(context, '全局', duration: Duration.zero, showClose: true);
    await tester.pumpAndSettle();
    expect(tester.getRect(toast), before);
    expect(message, findsNWidgets(2));
    final all = AndroidMessage.closeAll(context);
    await tester.pumpAndSettle();
    await all;
    expect(global.isClosed, isTrue);
    expect(local.isClosing, isFalse);
    top.close();
    local.close();
    await tester.pumpAndSettle();
  });

  testWidgets('暗色和浅色的各类消息对合成底色至少达到 4.5:1，不改显式颜色', (tester) async {
    final issues = <String>[];
    for (final mode in Brightness.values) {
      final context = await mount(tester, brightness: mode);
      for (final type in ThemeType.values) {
        final handle = AndroidMessage.show(context, '提示', type: type);
        await tester.pumpAndSettle();
        final vars = Div.of(tester.element(text('提示')));
        final bg = vars.currentBgColor;
        final a = Color.alphaBlend(vars.currentColor, bg).computeLuminance() + .05;
        final b = bg.computeLuminance() + .05;
        final ratio = a > b ? a / b : b / a;
        if (ratio < 4.5) issues.add('$mode ${type.name} ${ratio.toStringAsFixed(2)}');
        handle.close();
        await tester.pumpAndSettle();
      }
    }
    expect(issues, isEmpty);
  });

  testWidgets('250ms 从自身 1.5 倍高度滑入，替换和 closeAll 只影响消息分组', (tester) async {
    final context = await mount(tester);
    final notice = AndroidMessage.show(context, '第一条', duration: Duration.zero);
    await tester.pump();
    final start = tester.getTopLeft(message).dy;
    await tester.pump(Duration(milliseconds: 125));
    final half = tester.getTopLeft(message).dy;
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(message).dy;
    expect(start - end, 48 * 1.5);
    expect(half - end, closeTo(72 * (1 - Curves.fastOutSlowIn.transform(.5)), .01));
    final other = Notice.show(
      context,
      group: #other,
      duration: Duration.zero,
      builder: (_, _) => Center(child: Div(child: '独立通知')),
    );
    final next = AndroidMessage.show(context, '替换消息', duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(notice.isClosed, isTrue);
    expect(text('第一条'), findsNothing);
    expect(text('替换消息'), findsOneWidget);
    final all = AndroidMessage.closeAll(context);
    await tester.pumpAndSettle();
    await all;
    expect(next.isClosed, isTrue);
    expect(other.isClosed, isFalse);
    final closing = other.close();
    await tester.pumpAndSettle();
    await closing;
  });

  testWidgets('屏幕大底角按 45 度内缩，键盘弹出时恢复 8 像素间距', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: .new(0xffffffff),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).applyDisplayCornerRadii(
              BorderRadius.only(bottomLeft: Radius.circular(80), bottomRight: Radius.circular(60)),
            ),
            child: child!,
          ),
          home: SizedBox.expand(key: origin),
        ),
      ),
    );
    final notice = AndroidMessage.show(origin.currentContext!, '底角', duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(tester.getSize(message).width, 312);
    expect(tester.getBottomLeft(message).dy, 696);
    tester.view.viewInsets = FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getSize(message).width, 344);
    expect(tester.getBottomLeft(message).dy, 412);
    final closing = notice.close();
    await tester.pumpAndSettle();
    await closing;
  });
}
