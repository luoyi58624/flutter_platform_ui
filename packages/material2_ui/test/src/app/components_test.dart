import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

class _WithoutScrollChrome extends M2Components {
  const _WithoutScrollChrome();

  @override
  ScrollbarBuilder? get scrollbarBuilder => null;

  @override
  RefresherBuilder? get refresherBuilder => null;
}

void main() {
  testWidgets('切换子树预设保留滚动位置，空实现不会回退到 M2 或系统滚动条', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final refresh = RefreshController();
    var count = 0;
    final list = Scroll(
      controller: scroll,
      refreshController: refresh,
      onRefresh: () async {
        count++;
      },
      children: const [SizedBox(height: 1800)],
    );
    Future<void> mount(Components components) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Material2Root(
          child: ComponentProvider(components: components, child: list),
        ),
      ),
    );

    await mount(const _WithoutScrollChrome());
    expect(find.byType(RawScrollbar), findsNothing);
    await refresh.show();
    expect(count, 0);
    scroll.jumpTo(120);
    // 依赖变化时 Flutter 可替换 ScrollPosition；列表 State 和真实偏移应保留。
    final state = tester.state<ScrollableState>(find.byType(Scrollable));
    await mount(const M2Components());
    expect(find.byType(RawScrollbar), findsOneWidget);
    expect(tester.state<ScrollableState>(find.byType(Scrollable)), same(state));
    expect(scroll.offset, 120);
    scroll.jumpTo(0);
    final task = refresh.show();
    await tester.pumpAndSettle();
    await task;
    expect(count, 1);
    await mount(const Components());
    await refresh.show();
    expect(find.byType(RawScrollbar), findsNothing);
    expect(count, 1);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('单个容器可覆盖滚动条；编辑器只在外层安装一次，关闭时双轴均不安装', (tester) async {
    Future<void> mount(Widget child) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Material2Root(child: child),
      ),
    );
    final bars = find.byType(RawScrollbar);
    await mount(const Scroll.single(scrollbar: NoScrollbar(), child: SizedBox(height: 1000)));
    expect(bars, findsNothing);
    await mount(
      const ComponentProvider(
        components: Components(),
        child: Scroll.sliver(scrollbar: M2Scrollbar(), slivers: []),
      ),
    );
    expect(bars, findsOneWidget);
    await mount(const Editable(initialText: 'one\ntwo'));
    expect(bars, findsOneWidget);
    await mount(const Editable(initialText: 'one\ntwo', softWrap: false));
    expect(bars, findsNWidgets(2));
    await mount(const Editable(initialText: 'one\ntwo', softWrap: false, scrollbars: false));
    expect(bars, findsNothing);
  }, variant: TargetPlatformVariant.only(.windows));
}
