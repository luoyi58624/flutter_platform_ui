import 'package:material2_ui/src/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

void main() {
  final origin = GlobalKey();
  final toast = find.byType(M2Toast);
  Finder surface() => find.descendant(of: toast, matching: find.byType(Div)).first;

  Future<BuildContext> mount(
    WidgetTester tester, {
    Style? style,
    FocusNode? focus,
    VoidCallback? onTap,
    TextDirection direction = .ltr,
    Brightness brightness = .light,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      M2TestHost.build(
        Div(
          style: style,
          event: Event(onTap: (_) => onTap?.call()),
          child: Focus(
            focusNode: focus,
            autofocus: true,
            child: SizedBox.expand(key: origin),
          ),
        ),
        direction: direction,
        brightness: brightness,
      ),
    );
    await tester.pump();
    return origin.currentContext!;
  }

  testWidgets('复原 22 圆角、胶囊内外边距和半透明配色，提示读屏播报且指针完全穿透', (tester) async {
    var taps = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final context = await mount(tester, focus: focus, onTap: () => taps++);
    final semantics = tester.ensureSemantics();
    final notice = M2Toast.show(context, '已复制链接', duration: Duration.zero);
    await tester.pump();
    final rect = tester.getRect(toast);
    await tester.pump(Duration(milliseconds: 75));
    final fade = tester.widget<FadeTransition>(find.ancestor(of: toast, matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, .5);
    expect(tester.getRect(toast), rect);
    await tester.pumpAndSettle();
    final style = tester.widget<Div>(surface()).style!;
    expect(style.borderRadius, BorderRadius.circular(22));
    expect(style.padding, EdgeInsets.symmetric(horizontal: 24, vertical: 15));
    expect(style.margin, EdgeInsets.only(bottom: 24));
    expect(style.bgColor, Color(0xe6eeeeee));
    expect(style.color, Color(0xde000000));
    expect(tester.renderObject<RenderDiv>(surface()).boxSize.height, 50);
    expect(tester.getSize(toast).width, lessThan(312));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion), findsOneWidget);
    await tester.tapAt(tester.getCenter(toast));
    expect(taps, 1);
    expect(notice.isClosed, isFalse);
    final closing = notice.close();
    await tester.pumpAndSettle();
    await closing;
    semantics.dispose();
  });

  testWidgets('深色页面上浅色胶囊不透出背后的白字，显式半透明配色保留', (tester) async {
    final context = await mount(tester, brightness: .dark);
    for (final color in [null, const Color(0x80888888)]) {
      final notice = M2Toast.show(
        context,
        '已归档',
        style: Style(bgColor: color),
        duration: Duration.zero,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(surface()).style!.bgColor, color ?? const Color(0xffeeeeee));
      notice.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('位置和样式主题逐层合并，RTL 方向性对齐与局部覆盖跨根浮层', (tester) async {
    final context = await mount(
      tester,
      direction: .rtl,
      style: Style(
        vars: {
          M2ToastThemeData: M2ToastThemeData(
            alignment: AlignmentDirectional.topEnd,
            style: Style(bgColor: Color(0xff123456), padding: .all(10)),
          ),
          M2Toast: Style(vars: {M2ToastThemeData: M2ToastThemeData(alignment: AlignmentDirectional.topStart)}),
        },
      ),
    );
    final notice = M2Toast.show(
      context,
      '定制',
      duration: Duration.zero,
      style: Style(fontSize: 16),
      themeData: M2ToastThemeData(style: Style(color: Color(0xffabcdef))),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopRight(toast), Offset(336, 0));
    final style = tester.widget<Div>(surface()).style!;
    expect(style.bgColor, Color(0xff123456));
    expect(style.padding, EdgeInsets.all(10));
    expect(style.color, Color(0xffabcdef));
    final closing = notice.close();
    await tester.pumpAndSettle();
    await closing;
  });

  testWidgets('默认两秒自动关闭，多行避开键盘，替换和 closeAll 不干扰消息', (tester) async {
    final context = await mount(tester);
    tester.view.padding = FakeViewPadding(bottom: 30);
    tester.view.viewInsets = FakeViewPadding(bottom: 300);
    final notice = M2Toast.show(context, '第一行\n第二行');
    await tester.pump();
    await tester.pump(Duration(milliseconds: 150));
    expect(tester.getBottomLeft(toast).dy, 420);
    final render = tester.renderObject<RenderDiv>(surface());
    expect(render.localToGlobal(render.selfHitRect.bottomLeft).dy, 396);
    await tester.pump(Duration(milliseconds: 1849));
    expect(notice.isClosing, isFalse);
    await tester.pump(Duration(milliseconds: 1));
    expect(notice.isClosing, isTrue);
    await tester.pumpAndSettle();
    await notice.closed;
    final message = M2Message.show(context, '独立消息', duration: Duration.zero);
    final first = M2Toast.show(context, '第一条', duration: Duration.zero);
    await tester.pumpAndSettle();
    final next = M2Toast.show(context, '下一条', duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(first.isClosed, isTrue);
    expect(tester.widget<M2Toast>(toast).message, '下一条');
    final closing = M2Toast.closeAll(context);
    await tester.pumpAndSettle();
    await closing;
    expect(next.isClosed, isTrue);
    expect(message.isClosed, isFalse);
    final other = message.close();
    await tester.pumpAndSettle();
    await other;
  });
}
