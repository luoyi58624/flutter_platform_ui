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
  const padding = EdgeInsets.only(top: 24, bottom: 12);

  Widget page(Scaffold scaffold, {double keyboard = 0}) => Directionality(
    textDirection: .ltr,
    child: MediaQuery(
      data: MediaQueryData(
        padding: padding,
        viewPadding: padding,
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: TestFrame(
        alignment: .topLeft,
        child: SizedBox(width: 320, height: 480, child: scaffold),
      ),
    ),
  );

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
      const ElTestApp(
        home: Scaffold(body: body, footer: footer),
      ),
    );
    final overlay = Overlay.of(tester.element(find.byWidget(body)), rootOverlay: true);
    final height = Scaffold.footerHeightOf(overlay);
    expect(height.value, 48);
    await tester.pumpWidget(const ElTestApp(home: Scaffold(body: body)));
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
      await tester.pumpWidget(
        page(Scaffold(body: body, footer: footer, resizeToAvoidBottomInset: resize), keyboard: 180),
      );
      final target = find.byWidget(body);
      expect(tester.getSize(target).height, resize ? 300 : 432);
      expect(MediaQuery.viewInsetsOf(tester.element(target)).bottom, resize ? 0 : 180);
      expect(tester.getRect(find.byWidget(footer)).bottom, 480);
    }
  });
}
