import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

class _ReaderComponents extends AndroidComponents {
  const _ReaderComponents();

  @override
  ScrollbarBuilder get scrollbarBuilder =>
      (_) => const NoScrollbar();

  @override
  RefresherBuilder get refresherBuilder =>
      (_) => const AndroidRefresher();
}

void main() {
  // 以真正用于命中和绘制的条带为准，不依赖内部包装组件的类型。
  final bars = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.foregroundPainter is ScrollbarPainter,
  );

  for (final (platform, width) in [
    (TargetPlatform.windows, 6.0),
    (TargetPlatform.macOS, 6.0),
    (TargetPlatform.linux, 6.0),
    (TargetPlatform.android, 4.0),
    (TargetPlatform.fuchsia, 4.0),
    (TargetPlatform.iOS, 3.0),
  ]) {
    testWidgets('滚动条按平台选择尺寸和交互，切换明暗不丢失偏移', (tester) async {
      final scroll = GlobalKey<ScrollState>();
      final list = Scroll(key: scroll, children: const [SizedBox(height: 3000)]);
      Future<void> mount(Brightness brightness) {
        Components.instance = const AndroidComponents();
        return tester.pumpWidget(
          Directionality(
            textDirection: .ltr,
            child: ThemeModeProvider(
              data: ThemeModeData(brightness: brightness),
              child: App(child: list),
            ),
          ),
        );
      }

      await mount(.light);
      final bar = tester.widget<CustomPaint>(bars).foregroundPainter! as ScrollbarPainter;
      expect(bar.thickness, width);
      expect(bar.ignorePointer, isFalse);
      final desktop = platform == .windows || platform == .macOS || platform == .linux;
      expect(bar.color, desktop ? const Color(0x72000000) : const Color(0x66000000));
      scroll.currentState!.jumpTo(100);
      await tester.pumpAndSettle();
      expect(bar.fadeoutOpacityAnimation.value, 1);
      final end = tester.getSize(bars).bottomRight(Offset.zero) - Offset(width / 2 + bar.crossAxisMargin, 15);
      expect(bar.hitTest(end), isTrue);
      await mount(.dark);
      expect(bar.color, desktop ? const Color(0x8bffffff) : const Color(0x80ffffff));
      expect(scroll.currentState!.offset, 100);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('平台策略优先采用本层列表的 scrollBehavior，不影响相邻列表', (tester) async {
    Components.instance = const AndroidComponents();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: App(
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
    expect(painters.map((p) => (p.thickness, p.ignorePointer)), [(4.0, false), (6.0, false)]);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('切换预设保留滚动位置，关闭滚动条不影响下拉刷新', (tester) async {
    final scroll = GlobalKey<ScrollState>();
    var count = 0;
    const row = ValueKey('content');
    Scroll list() => Scroll(
      key: scroll,
      onRefresh: () async {
        count++;
      },
      children: const [SizedBox(key: row, height: 1800)],
    );
    Future<void> mount(Components components) {
      Components.instance = components;
      return tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: App(child: list()),
        ),
      );
    }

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
    scroll.currentState!.jumpTo(120);
    // 切换滚动预设时，列表 State 和真实偏移都应保留。
    final state = scroll.currentState!;
    await mount(const AndroidComponents());
    expect(bars, findsOneWidget);
    expect(scroll.currentState!, same(state));
    expect(scroll.currentState!.offset, 120);
    scroll.currentState!.jumpTo(0);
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
    Future<void> mount(Widget child, {Components components = const AndroidComponents()}) {
      Components.instance = components;
      return tester.pumpWidget(
        App(
          child: WidgetsApp(color: const .new(0xffffffff), builder: (_, _) => child),
        ),
      );
    }

    await mount(const Scroll(scrollbar: NoScrollbar(), children: [SizedBox(height: 1000)]));
    expect(bars, findsNothing);
    await mount(
      const Scroll(scrollbar: AndroidScrollbar(), children: <Widget>[]),
      components: const _ReaderComponents(),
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
