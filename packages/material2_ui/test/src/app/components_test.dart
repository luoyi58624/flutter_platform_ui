import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

class _ReaderComponents extends M2Components {
  const _ReaderComponents();

  @override
  ScrollbarBuilder get scrollbarBuilder =>
      (_) => const NoScrollbar();

  @override
  RefresherBuilder get refresherBuilder =>
      (_) => AndroidRefresher();
}

void main() {
  // 以真正用于命中和绘制的条带为准，不依赖内部包装组件的类型。
  final bars = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.foregroundPainter is ScrollbarPainter,
  );

  for (final (platform, width, passive) in [
    (TargetPlatform.windows, 6.0, false),
    (TargetPlatform.macOS, 6.0, false),
    (TargetPlatform.linux, 6.0, false),
    (TargetPlatform.android, 4.0, true),
    (TargetPlatform.fuchsia, 4.0, true),
    (TargetPlatform.iOS, 3.0, false),
  ]) {
    testWidgets('滚动条按平台选择尺寸和交互，切换明暗不丢失偏移', (tester) async {
      final scroll = ScrollDriver();
      addTearDown(scroll.dispose);
      final list = Scroll(controller: scroll, children: const [SizedBox(height: 3000)]);
      Future<void> mount(Brightness brightness) => tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: ThemeModeProvider(
            data: ThemeModeData(brightness: brightness),
            child: Material2Root(child: list),
          ),
        ),
      );
      await mount(.light);
      final bar = tester.widget<CustomPaint>(bars).foregroundPainter! as ScrollbarPainter;
      expect(bar.thickness, width);
      expect(bar.ignorePointer, passive);
      final desktop = platform == .windows || platform == .macOS || platform == .linux;
      expect(bar.color, desktop ? const Color(0x72000000) : const Color(0x66000000));
      scroll.jumpTo(100);
      await tester.pumpAndSettle();
      expect(bar.fadeoutOpacityAnimation.value, 1);
      final end = tester.getSize(bars).bottomRight(Offset.zero) - Offset(width / 2 + bar.crossAxisMargin, 15);
      expect(bar.hitTest(end), !passive && platform != .iOS);
      await mount(.dark);
      expect(bar.color, desktop ? const Color(0x8bffffff) : const Color(0x80ffffff));
      expect(scroll.offset, 100);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('平台策略优先采用本层列表的 scrollBehavior，不影响相邻列表', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Material2Root(
          child: Column(
            children: [
              Expanded(
                child: Scroll(
                  scrollBehavior: const ScrollBehavior().copyWith(platform: .android),
                  children: const [SizedBox(height: 1000)],
                ),
              ),
              const Expanded(child: Scroll(children: [SizedBox(height: 1000)])),
            ],
          ),
        ),
      ),
    );
    final painters = tester.widgetList<CustomPaint>(bars).map((w) => w.foregroundPainter! as ScrollbarPainter);
    expect(painters.map((p) => (p.thickness, p.ignorePointer)), [(4.0, true), (6.0, false)]);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('切换预设保留滚动位置，关闭滚动条不影响下拉刷新', (tester) async {
    final scroll = ScrollDriver();
    addTearDown(scroll.dispose);
    var count = 0;
    const row = ValueKey('content');
    final list = Scroll(
      controller: scroll,
      onRefresh: () async {
        count++;
      },
      children: const [SizedBox(key: row, height: 1800)],
    );
    Future<void> mount(Components components) => tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Material2Root(
          child: ComponentProvider(components: components, child: list),
        ),
      ),
    );

    Future<void> pull({required bool movesContent}) async {
      final gesture = await tester.startGesture(const .new(200, 100));
      await gesture.moveBy(const .new(0, 30));
      await gesture.moveBy(const .new(0, 180));
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(row)).dy, movesContent ? greaterThan(0) : isZero);
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await mount(const _ReaderComponents());
    expect(bars, findsNothing);
    await pull(movesContent: false);
    expect(count, 1);
    scroll.jumpTo(120);
    // 依赖变化时 Flutter 可替换 ScrollHostPosition；列表 State 和真实偏移应保留。
    final state = scroll.position;
    await mount(const M2Components());
    expect(bars, findsOneWidget);
    expect(scroll.position, same(state));
    expect(scroll.offset, 120);
    scroll.jumpTo(0);
    await pull(movesContent: true);
    expect(count, 2);
    await mount(const Components());
    expect(bars, findsOneWidget);
    await pull(movesContent: true);
    expect(count, 3);
    await mount(const _ReaderComponents());
    expect(bars, findsNothing);
    await pull(movesContent: false);
    expect(count, 4);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('单个容器可覆盖滚动条；编辑器只在外层安装一次，关闭时双轴均不安装', (tester) async {
    Future<void> mount(Widget child) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Material2Root(child: child),
      ),
    );
    await mount(const Scroll.single(scrollbar: NoScrollbar(), child: SizedBox(height: 1000)));
    expect(bars, findsNothing);
    await mount(
      const ComponentProvider(
        components: _ReaderComponents(),
        child: Scroll.virtual(scrollbar: M2Scrollbar(), segments: []),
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
