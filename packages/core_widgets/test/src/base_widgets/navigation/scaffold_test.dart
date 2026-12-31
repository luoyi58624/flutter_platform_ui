import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart' show ElTestApp;
import '../../../support/layout.dart' show TestFrame;

void main() {
  const header = SizedBox(height: 56);
  const footer = SizedBox(height: 48);
  const body = SizedBox.expand();
  const EdgeInsets padding = .only(top: 24, bottom: 12);
  const EdgeInsets allSides = .fromLTRB(8, 24, 16, 12);

  Widget page(Scaffold scaffold, {double keyboard = 0, EdgeInsets insets = padding, Style? theme}) => App(
    style: theme,
    child: Directionality(
      textDirection: .ltr,
      child: MediaQuery(
        data: .new(
          padding: insets,
          viewPadding: insets,
          viewInsets: .only(bottom: keyboard),
        ),
        child: TestFrame(
          alignment: .topLeft,
          child: SizedBox(width: 320, height: 480, child: scaffold),
        ),
      ),
    ),
  );

  testWidgets('顶栏阴影只跟正文首层垂直位置，栏内、内嵌及水平方向互不干扰', (tester) async {
    final top = GlobalKey<ScrollState>(), bottom = GlobalKey<ScrollState>();
    final outer = GlobalKey<ScrollState>(), inner = GlobalKey<ScrollState>();
    Widget section(GlobalKey<ScrollState> key) => SizedBox(
      height: 60,
      child: Scroll.single(key: key, child: const SizedBox(height: 800)),
    );
    final content = Scroll(
      key: outer,
      initialPixels: 50,
      overflowX: true,
      children: [
        SizedBox(width: 500, child: section(inner)),
        const SizedBox(width: 500, height: 1200),
      ],
    );
    await tester.pumpWidget(page(.new(appBar: section(top), footer: section(bottom), body: content)));
    final under = tester.state<ScaffoldState>(find.byType(Scaffold)).scrolledUnder;
    expect(under.value, isTrue);
    outer.currentState!.jumpTo(0);
    expect(under.value, isFalse);
    for (final key in [top, bottom, inner]) {
      key.currentState!.jumpTo(60);
      expect(under.value, isFalse);
    }
    await outer.currentState!.scrollTo(x: 50);
    expect(under.value, isFalse);
    outer.currentState!.jumpTo(80);
    expect(under.value, isTrue);
    await tester.pumpWidget(page(.new(body: body)));
    await tester.pumpAndSettle();
    expect(under.value, isFalse);
  });

  testWidgets('首行删除而尾部补齐，正文范围不变的锚点校正仍能收回阴影', (tester) async {
    final key = GlobalKey<ScrollState>();
    Widget content() => page(
      .new(
        body: Scroll(
          key: key,
          initialPixels: 80,
          children: [VirtualList.builder(itemCount: 100, itemExtent: 40, itemBuilder: (_, _) => const SizedBox())],
        ),
      ),
    );
    await tester.pumpWidget(content());
    final under = tester.state<ScaffoldState>(find.byType(Scaffold)).scrolledUnder;
    final state = key.currentState!;
    final max = state.maxScrollExtent;
    expect(under.value, isTrue);
    state
      ..notifyItemsRemoved(0, 2)
      ..notifyItemsInserted(98, 2);
    await tester.pumpWidget(content());
    await tester.pumpAndSettle();
    expect(state.maxScrollExtent, max);
    expect(state.offset, 0);
    expect(under.value, isFalse);
  });

  testWidgets('默认避让四边，关闭后恢复安全区信息且不重新挂载正文', (tester) async {
    final target = find.byWidget(body);
    await tester.pumpWidget(page(.new(body: body), insets: allSides));
    final element = tester.element(target);
    expect(tester.getRect(target), const Rect.fromLTRB(8, 24, 304, 468));
    expect(MediaQuery.paddingOf(element), EdgeInsets.zero);
    expect(MediaQuery.viewPaddingOf(element), EdgeInsets.zero);

    await tester.pumpWidget(page(.new(body: body, safeArea: false), insets: allSides));
    expect(tester.element(target), same(element));
    expect(tester.getRect(target), const Rect.fromLTRB(0, 0, 320, 480));
    expect(MediaQuery.paddingOf(element), allSides);
    expect(MediaQuery.viewPaddingOf(element), allSides);
  });

  testWidgets('顶栏和底栏只接管所在边，正文嵌套 SafeArea 不重复留白', (tester) async {
    final target = find.byWidget(body);
    final bar = AppBar(child: header);
    await tester.pumpWidget(
      page(
        .new(appBar: bar, body: body),
        insets: allSides,
      ),
    );
    expect(tester.getRect(find.byWidget(bar)), const Rect.fromLTRB(0, 0, 320, 80));
    expect(tester.getRect(target), const Rect.fromLTRB(8, 80, 304, 468));
    expect(MediaQuery.paddingOf(tester.element(target)), EdgeInsets.zero);

    await tester.pumpWidget(
      page(
        .new(appBar: bar, body: body, safeArea: false),
        insets: allSides,
      ),
    );
    expect(tester.getRect(target), const Rect.fromLTRB(0, 80, 320, 480));
    expect(MediaQuery.paddingOf(tester.element(target)), allSides.copyWith(top: 0));

    final nested = SafeArea(child: body);
    await tester.pumpWidget(
      page(
        .new(body: nested, footer: footer),
        insets: allSides,
      ),
    );
    expect(tester.getRect(find.byWidget(nested)), const Rect.fromLTRB(8, 24, 304, 432));
    expect(tester.getRect(target), const Rect.fromLTRB(8, 24, 304, 432));
    expect(MediaQuery.paddingOf(tester.element(find.byWidget(footer))), allSides);
  });

  testWidgets('页面使用 App 提供的底色，跟随 bgColor 变化并允许显式覆盖', (tester) async {
    Color? background() => tester.renderObject<RenderDiv>(find.byType(Scaffold)).committedResolvedStyle.box.bgColor;
    Color? observed;
    final reader = Builder(
      builder: (context) {
        observed = Scaffold.of(context).style.bgColor;
        return body;
      },
    );
    final screen = Scaffold(body: reader);
    await tester.pumpWidget(page(screen));
    expect(background(), const Color(0xffeeeeee));

    for (final color in const <Color>[.new(0xff314159), .new(0xfffefefe)]) {
      await tester.pumpWidget(page(screen, theme: .new(vars: {Tokens.bgColor: color})));
      expect(background(), color);
      expect(observed, color);
    }

    const explicit = Color(0x00000000);
    await tester.pumpWidget(
      page(
        const .new(
          style: .new(bgColor: explicit),
          body: body,
        ),
        theme: const .new(vars: {Tokens.bgColor: Color(0xff314159)}),
      ),
    );
    expect(background(), explicit);

    await tester.pumpWidget(page(.new(style: const .new(), body: reader)));
    expect(background(), isNull);
    expect(observed, isNull);
  });

  testWidgets('无需组件预设，顶栏和底栏按自身高度布局，各区域共享页面背景', (tester) async {
    const background = Color(0xff213547);
    await tester.pumpWidget(
      page(
        const Scaffold(
          style: Style(bgColor: background),
          appBar: header,
          body: body,
          footer: footer,
        ),
      ),
    );
    expect(tester.getRect(find.byWidget(header)), const Rect.fromLTWH(0, 0, 320, 56));
    expect(tester.getRect(find.byWidget(body)), const Rect.fromLTWH(0, 56, 320, 376));
    expect(tester.getRect(find.byWidget(footer)), const Rect.fromLTWH(0, 432, 320, 48));
    for (final child in [header, body, footer]) {
      final context = tester.element(find.byWidget(child));
      expect(
        find.ancestor(
          of: find.byWidget(child),
          matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == background),
        ),
        findsOneWidget,
      );
      expect(MediaQuery.paddingOf(context), child == body ? EdgeInsets.zero : padding);
    }
  });

  testWidgets('后代读取最近的页面状态，页面外可空查询或报错', (tester) async {
    final key = GlobalKey<ScaffoldState>();
    const inner = Scaffold(body: body);
    await tester.pumpWidget(page(Scaffold(key: key, appBar: header, body: inner, footer: footer)));
    final outside = key.currentContext!;
    expect(Scaffold.maybeOf(outside), isNull);
    expect(() => Scaffold.of(outside), throwsFlutterError);
    final outer = Scaffold.of(tester.element(find.byWidget(header)));
    expect(outer.inAppBar, isTrue);
    expect(outer.state, same(key.currentState));
    final bottom = Scaffold.of(tester.element(find.byWidget(footer)), listen: false);
    expect(bottom.inAppBar, isFalse);
    expect(bottom.state, same(outer.state));
    expect(outer.state.hasFooter, isTrue);
    final nearest = Scaffold.of(tester.element(find.byWidget(body)));
    expect(nearest.inAppBar, isFalse);
    expect(nearest.state.widget, same(inner));
    expect(nearest.state.hasFooter, isFalse);
    expect(nearest.state.footerSize, isNull);
  });

  testWidgets('等价配置和键盘尺寸变化不刷新作用域，槽位替换和页面配置变化仍通知订阅者', (tester) async {
    final seen = <Scaffold>[];
    final child = Builder(
      builder: (context) {
        seen.add(Scaffold.of(context).state.widget);
        return body;
      },
    );
    var reads = 0;
    final bar = Builder(
      builder: (context) {
        expect(Scaffold.of(context, listen: false).inAppBar, isTrue);
        reads++;
        return header;
      },
    );
    Widget screen({Widget bottom = footer, bool extend = false, double keyboard = 0}) => page(
      .new(appBar: bar, body: child, footer: bottom, extendBody: extend),
      keyboard: keyboard,
    );

    await tester.pumpWidget(screen());
    await tester.pumpWidget(screen());
    await tester.pumpWidget(screen(keyboard: 180));
    expect(seen, hasLength(1));

    const replacement = SizedBox(height: 60);
    await tester.pumpWidget(screen(bottom: replacement));
    await tester.pumpWidget(screen(bottom: replacement, extend: true));
    expect(seen.map((config) => (config.footer, config.extendBody)), [
      (footer, false),
      (replacement, false),
      (replacement, true),
    ]);
    expect(reads, 1);
  });

  testWidgets('首次布局后可读实测尺寸，底栏变化及移除不会留下旧尺寸', (tester) async {
    late ScaffoldState state;
    final child = Builder(
      builder: (context) {
        state = Scaffold.of(context).state;
        return body;
      },
    );
    final height = ValueNotifier(48.0);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      page(
        Scaffold(
          appBar: header,
          body: child,
          footer: ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (_, value, _) => SizedBox(height: value),
          ),
        ),
      ),
    );
    expect(state.size, const Size(320, 480));
    expect(state.appBarSize, const Size(320, 56));
    expect(state.bodySize, const Size(320, 376));
    expect(state.footerSize, const Size(320, 48));
    height.value = 80;
    await tester.pump();
    expect(state.footerSize, const Size(320, 80));
    expect(state.bodySize, const Size(320, 344));
    await tester.pumpWidget(page(Scaffold(body: child)));
    expect(state.hasAppBar, isFalse);
    expect(state.hasFooter, isFalse);
    expect(state.appBarSize, isNull);
    expect(state.footerSize, isNull);
    expect(state.bodySize, state.size);
  });

  testWidgets('根浮层读取实际底栏高度，移除底栏后归零', (tester) async {
    await tester.pumpWidget(
      const App(
        child: ElTestApp(
          home: Scaffold(body: body, footer: footer),
        ),
      ),
    );
    final overlay = Overlay.of(tester.element(find.byWidget(body)), rootOverlay: true);
    final height = Scaffold.footerHeightOf(overlay);
    expect(height.value, 48);
    await tester.pumpWidget(
      const App(
        child: ElTestApp(home: Scaffold(body: body)),
      ),
    );
    expect(height.value, 0);
  });

  testWidgets('正文延伸到栏后方时保留相应安全区', (tester) async {
    for (final top in [false, true]) {
      for (final bottom in [false, true]) {
        await tester.pumpWidget(
          page(Scaffold(appBar: header, body: body, footer: footer, extendBodyBehindAppBar: top, extendBody: bottom)),
        );
        final target = find.byWidget(body);
        expect(tester.getRect(target), Rect.fromLTRB(0, top ? 0 : 56, 320, bottom ? 480 : 432));
        expect(
          MediaQuery.paddingOf(tester.element(target)),
          EdgeInsets.only(top: top ? 24 : 0, bottom: bottom ? 12 : 0),
        );
      }
    }
  });

  testWidgets('键盘与底栏重叠只避让一次，底栏始终贴底', (tester) async {
    for (final resize in [true, false]) {
      for (final safe in [true, false]) {
        await tester.pumpWidget(
          page(.new(body: body, footer: footer, safeArea: safe, resizeToAvoidBottomInset: resize), keyboard: 180),
        );
        final target = find.byWidget(body);
        expect(tester.getRect(target), Rect.fromLTRB(0, safe ? 24 : 0, 320, resize ? 300 : 432));
        expect(MediaQuery.viewInsetsOf(tester.element(target)).bottom, resize ? 0 : 180);
        expect(tester.getRect(find.byWidget(footer)).bottom, 480);
      }
    }
  });
}
