import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  const target = Div(style: Style(width: 48, height: 48));
  const panel = Div(style: Style(width: 120, height: 80));

  testWidgets('未开启 preventBack 时正常退页；开启后先关闭弹窗，再返回上一页', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ElTestApp(navigatorKey: navigator));
    for (final preventBack in [false, true]) {
      final key = GlobalKey<PopupState>();
      final events = <bool>[];
      navigator.currentState!.push<void>(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => Div(
            style: Style(alignment: Alignment.center),
            child: Popup(
              key: key,
              preventBack: preventBack,
              transition: const .slide(duration: Duration(milliseconds: 300)),
              onOpenChanged: events.add,
              builder: (_) => panel,
              child: target,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      key.currentState!.open();
      await tester.pumpAndSettle();
      expect(await tester.binding.handlePopRoute(), isTrue);
      if (preventBack) {
        expect(key.currentState!.isOpen, isFalse);
        expect(events, [true, false]);
        await tester.pump();
        expect(navigator.currentState!.canPop(), isTrue);
        expect(find.byWidget(panel), findsOneWidget);
        // 面板还在退场，但此时不应再拦截下一次返回。
        expect(await tester.binding.handlePopRoute(), isTrue);
      }
      await tester.pumpAndSettle();
      expect(key.currentState, isNull);
      expect(navigator.currentState!.canPop(), isFalse);
    }
  });

  testWidgets('同帧逆序打开按展示顺序返回，指针换位置不多占一层', (tester) async {
    final first = GlobalKey<PopupState>();
    final second = GlobalKey<PopupState>();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ElTestApp(
        navigatorKey: navigator,
        home: Column(
          children: [
            Popup.pointer(
              key: first,
              preventBack: true,
              transition: const .slide(duration: Duration(milliseconds: 160)),
              builder: (_) => panel,
              child: target,
            ),
            Popup(key: second, preventBack: true, builder: (_) => panel, child: target),
          ],
        ),
      ),
    );
    second.currentState!.open();
    first.currentState!.open(position: const Offset(240, 240));
    await tester.pumpAndSettle();
    first.currentState!.open(position: const Offset(400, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(first.currentState!.isOpen, isFalse);
    expect(second.currentState!.isOpen, isTrue);
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(second.currentState!.isOpen, isFalse);
    expect(await navigator.currentState!.maybePop(), isFalse);
  });

  testWidgets('嵌套弹窗只关闭最内层；关闭拦截或卸载时释放路由', (tester) async {
    final outer = GlobalKey<PopupState>();
    final inner = GlobalKey<PopupState>();
    final navigator = GlobalKey<NavigatorState>();
    Widget host(bool preventBack) => ElTestApp(
      navigatorKey: navigator,
      home: Div(
        style: Style(alignment: Alignment.center),
        child: Popup(
          key: outer,
          preventBack: preventBack,
          builder: (_) => Popup(key: inner, preventBack: true, builder: (_) => panel, child: target),
          child: target,
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    outer.currentState!.open();
    await tester.pumpAndSettle();
    inner.currentState!.open();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(outer.currentState!.isOpen, isTrue);
    expect(inner.currentState!.isOpen, isFalse);
    await tester.pumpWidget(host(false));
    expect(await navigator.currentState!.maybePop(), isFalse);
    await tester.pumpWidget(host(true));
    expect(ModalRoute.of(outer.currentContext!)!.popDisposition, RoutePopDisposition.doNotPop);
    await tester.pumpWidget(ElTestApp(navigatorKey: navigator));
    await tester.pumpAndSettle();
    expect(await navigator.currentState!.maybePop(), isFalse);
  });
}
