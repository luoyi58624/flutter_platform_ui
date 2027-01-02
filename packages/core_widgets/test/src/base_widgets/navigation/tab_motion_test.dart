import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Pages extends PageDriver {
  _Pages({super.initialPage});
  bool get observed => hasListeners;
}

/// 只观察平台收到的连续进度，不改变标题的交互行为。
class _ObservedTabs extends Tabs<String> {
  const _ObservedTabs({
    required super.tabs,
    super.equalWidth,
    super.centerActive,
    super.controller,
    super.onChanged,
    super.indicator,
    required this.progress,
  });

  final Map<int, double> progress;

  @override
  TabsState<String> createState() => _ObservedState();
}

class _ObservedState extends TabsState<String> {
  @override
  Widget buildTab(BuildContext context, TabItemState<String> tab, Div row) {
    (widget as _ObservedTabs).progress[tab.index] = tab.progress;
    return row;
  }
}

void main() {
  Finder row(int id) =>
      find.byWidgetPredicate((w) => w is Div && w.child == 'T$id' && w.semantics?.properties.role == SemanticsRole.tab);

  const sizes = [86.0, 116.0, 80.0, 144.0, 96.0, 110.0, 120.0];
  final tabs = [
    for (final (id, width) in sizes.indexed)
      TabItem(
        value: 'id$id',
        label: 'T$id',
        style: .new(width: width),
      ),
  ];

  Widget host(
    PageDriver pages, {
    required Tabs<String> strip,
    double width = 260,
    TextDirection direction = .ltr,
    bool reduced = false,
    bool showPages = true,
  }) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: .new(disableAnimations: reduced),
      child: Center(
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: .min,
            children: [
              strip,
              if (showPages)
                SizedBox(
                  height: 160,
                  child: PageView(
                    key: ObjectKey(pages),
                    controller: pages,
                    physics: .clamp,
                    children: [for (final item in strip.tabs) Div(child: item.value)],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('受控页签拒绝翻页时正文和标题一起归位，回传选择后才切页', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    final changes = <String?>[];
    Widget scene(String value) => host(
      pages,
      strip: Tabs<String>(controller: pages, value: value, tabs: tabs, onChanged: changes.add),
    );
    await tester.pumpWidget(scene('id0'));
    await tester.pumpAndSettle();
    pages.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(changes, ['id1']);
    expect(pages.page, 0);
    expect(tester.widget<Div>(row(0)).selected, isTrue);
    await tester.pumpWidget(scene('id1'));
    await tester.pumpAndSettle();
    expect(pages.page, 1);
    expect(tester.widget<Div>(row(1)).selected, isTrue);
    expect(changes, ['id1']);
  });

  for (final direction in TextDirection.values) {
    testWidgets('${direction.name} 不居中时，点选和滑动翻页都自动露出相邻项，按标题的实际宽度计算', (tester) async {
      final pages = PageDriver();
      addTearDown(pages.dispose);
      await tester.pumpWidget(
        host(
          pages,
          width: 282,
          direction: direction,
          strip: Tabs<String>(controller: pages, equalWidth: false, tabs: tabs),
        ),
      );
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(Tabs<String>));
      Rect visible(int i) => viewport.intersect(tester.getRect(row(i)));
      expect(visible(3).isEmpty, isTrue);
      await tester.tap(row(2), kind: .mouse);
      await tester.pumpAndSettle();
      expect(pages.page, 2);
      expect(visible(3).width, closeTo(40, .1));
      await tester.tapAt(visible(3).center, kind: .mouse);
      await tester.pumpAndSettle();
      expect(pages.page, 3);
      expect(visible(4).width, closeTo(sizes[3] * .4, .1));
      await tester.drag(find.byType(PageView), .new(direction == .ltr ? -200 : 200, 0));
      await tester.pumpAndSettle();
      expect(pages.page, 4);
      expect(visible(5).width, closeTo(40, .1));
    });

    testWidgets('${direction.name} 共享 PageDriver：滑动中按相邻两项的实测位置插值，并让标题居中', (tester) async {
      final pages = PageDriver(initialPage: 2);
      addTearDown(pages.dispose);
      final changes = <String?>[];
      final progress = <int, double>{};
      late Rect line;
      await tester.pumpWidget(
        host(
          pages,
          direction: direction,
          strip: _ObservedTabs(
            tabs: tabs,
            equalWidth: false,
            centerActive: true,
            controller: pages,
            onChanged: changes.add,
            progress: progress,
            indicator: (_, rect) => line = rect,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(PageView));
      expect(tester.getCenter(row(2)).dx, closeTo(viewport.center.dx, .01));
      expect(tester.widget<Div>(row(2)).selected, isTrue);
      expect(changes, isEmpty);
      final sign = direction == .ltr ? -1.0 : 1.0;
      final press = await tester.startGesture(viewport.center);
      await press.moveBy(.new(sign * 24, 0));
      await tester.pump();
      await press.moveBy(.new(sign * 110, 0));
      await tester.pump();
      final fraction = pages.page! - 2;
      expect(fraction, inExclusiveRange(.25, .6));
      expect(progress[2], closeTo(1 - fraction, .001));
      expect(progress[3], closeTo(fraction, .001));
      final actual = Rect.lerp(tester.getRect(row(2)), tester.getRect(row(3)), fraction)!;
      final origin = tester.getTopLeft(row(direction == .ltr ? 0 : tabs.length - 1));
      expect(actual.center.dx, closeTo(viewport.center.dx, .05));
      expect(line.left + origin.dx, closeTo(actual.left, .05));
      expect(line.width, closeTo(actual.width, .05));
      expect(changes, isEmpty);
      await press.moveBy(.new(sign * 74, 0));
      await press.up();
      await tester.pumpAndSettle();
      expect(pages.page, closeTo(3, .01));
      expect(progress[2], 0);
      expect(progress[3], 1);
      expect(tester.widget<Div>(row(3)).selected, isTrue);
      expect(changes, ['id3']);
      pages.jumpToPage(6);
      await tester.pumpAndSettle();
      expect(row(6).hitTestable(), findsOneWidget);
      expect(changes, ['id3', 'id6']);
    });
  }

  testWidgets('按标题跨页只发目标值，动画打断从真实进度继续；外部命令与重排不互相回写', (tester) async {
    final pages = PageDriver(initialPage: 2);
    final model = ValueNotifier<String?>('id0');
    final changes = <String?>[];
    addTearDown(pages.dispose);
    addTearDown(model.dispose);
    late Rect line;
    Widget scene(List<TabItem<String>> items, {bool reduced = false}) => host(
      pages,
      width: 760,
      reduced: reduced,
      strip: Tabs<String>(
        controller: pages,
        modelValue: model,
        onChanged: changes.add,
        indicator: (_, rect) => line = rect,
        tabs: items,
      ),
    );
    await tester.pumpWidget(scene(tabs));
    await tester.pumpAndSettle();
    expect(pages.page, 0);
    expect(changes, isEmpty);
    await tester.tap(row(5));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    final mid = pages.page!;
    expect(mid, inExclusiveRange(0, 5));
    expect(line.left / line.width, closeTo(mid, .01));
    expect(changes, ['id5']);
    await tester.tap(row(1));
    await tester.pump();
    expect(pages.page, closeTo(mid, .01));
    await tester.pumpAndSettle();
    expect(pages.page, closeTo(1, .01));
    expect(model.value, 'id1');
    expect(changes, ['id5', 'id1']);
    model.value = 'id4';
    await tester.pumpAndSettle();
    expect(pages.page, closeTo(4, .01));
    await tester.pumpWidget(scene(tabs.reversed.toList(), reduced: true));
    await tester.pumpAndSettle();
    expect(pages.page, 2);
    expect(changes, ['id5', 'id1', 'id4']);
    await tester.tap(row(3));
    await tester.pump();
    expect(pages.page, 3);
    expect(model.value, 'id3');
    expect(pages.isScrolling, isFalse);
  });

  testWidgets('换控制器或卸载后不再监听旧页，外部模型和控制器仍归调用方所有', (tester) async {
    final first = _Pages();
    final second = _Pages(initialPage: 3);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final changes = <String?>[];
    Widget build(PageDriver pages) => host(
      pages,
      strip: Tabs<String>(tabs: tabs, controller: pages, onChanged: changes.add),
    );
    await tester.pumpWidget(build(first));
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(second));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(row(3)).selected, isTrue);
    expect(first.observed, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(second.observed, isFalse);
    expect(changes, isEmpty);
  });

  testWidgets('先滚到远处再点击，标题从当前位置居中，不能先闪回原来的页签', (tester) async {
    final pages = PageDriver();
    addTearDown(pages.dispose);
    await tester.pumpWidget(
      host(
        pages,
        strip: Tabs<String>(tabs: tabs, equalWidth: false, centerActive: true, controller: pages),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = Scroll.of(tester.element(row(0)));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    final before = tester.getCenter(row(5));
    await tester.tap(row(5));
    await tester.pump();
    expect(tester.getCenter(row(5)), before);
    await tester.pump(const .new(milliseconds: 80));
    expect(row(5).hitTestable(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(pages.page, 5);
    expect(tester.getCenter(row(5)).dx, closeTo(tester.getCenter(find.byType(PageView)).dx, .1));
  });

  testWidgets('手指接管跨页动画，标题和模型停在实际到达的页，不再滚向旧目标', (tester) async {
    final pages = PageDriver();
    final active = ValueNotifier<String?>('id0');
    addTearDown(pages.dispose);
    addTearDown(active.dispose);
    await tester.pumpWidget(
      host(
        pages,
        strip: Tabs<String>(tabs: tabs, equalWidth: false, centerActive: true, controller: pages, modelValue: active),
      ),
    );
    await tester.pumpAndSettle();
    active.value = 'id6';
    await tester.pump();
    await tester.pump(const .new(milliseconds: 100));
    expect(pages.page, inExclusiveRange(1, 5));
    final viewport = tester.getRect(find.byType(PageView));
    final drag = await tester.startGesture(viewport.center);
    await drag.moveBy(const .new(30, 0));
    await drag.moveBy(const .new(135, 0));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    final finalPage = pages.page!.round();
    expect(finalPage, inInclusiveRange(1, 4));
    expect(active.value, 'id$finalPage');
    expect(tester.getCenter(row(finalPage)).dx, closeTo(viewport.center.dx, .1));
  });

  testWidgets('PageView 稍后才挂载也要对齐外部值，更改 value 不触发用户回调', (tester) async {
    final pages = PageDriver();
    final changes = <String?>[];
    addTearDown(pages.dispose);
    Tabs<String> bar(String value) => Tabs<String>(tabs: tabs, value: value, controller: pages, onChanged: changes.add);
    final strip = bar('id3');
    await tester.pumpWidget(host(pages, strip: strip, showPages: false));
    await tester.pumpAndSettle();
    expect(pages.attached, isFalse);
    await tester.pumpWidget(host(pages, strip: strip));
    await tester.pumpAndSettle();
    expect(pages.page, 3);
    await tester.pumpWidget(host(pages, strip: bar('id5'), reduced: true));
    await tester.pumpAndSettle();
    expect(pages.page, 5);
    expect(changes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('正文还未挂载时的选择优先于初始页；拖过半程又拖回不提交新值', (tester) async {
    final pages = PageDriver();
    final changes = <String?>[];
    addTearDown(pages.dispose);
    final strip = Tabs<String>(tabs: tabs, controller: pages, onChanged: changes.add);
    await tester.pumpWidget(host(pages, strip: strip, showPages: false));
    await tester.tap(row(1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(pages, strip: strip));
    await tester.pumpAndSettle();
    expect(pages.page, 1);
    final drag = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await drag.moveBy(const .new(-24, 0));
    await drag.moveBy(const .new(-164, 0));
    await tester.pump();
    expect(pages.page, greaterThan(1.5));
    expect(changes, ['id1']);
    await drag.moveBy(const .new(155, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(pages.page, 1);
    expect(changes, ['id1']);
  });

  testWidgets('拖动未完成便移除共享控制器，独立标题回到选中值并继续响应点击', (tester) async {
    final pages = PageDriver(initialPage: 2);
    addTearDown(pages.dispose);
    late Rect line;
    Tabs<String> bar(PageDriver? driver) =>
        Tabs<String>(tabs: tabs, controller: driver, indicator: (_, rect) => line = rect);
    await tester.pumpWidget(host(pages, strip: bar(pages), width: 760));
    await tester.pumpAndSettle();
    final old = line;
    final drag = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await drag.moveBy(const .new(-30, 0));
    await drag.moveBy(const .new(-240, 0));
    await tester.pump();
    expect(line, isNot(old));
    await tester.pumpWidget(host(pages, strip: bar(null), width: 760));
    await drag.up();
    await tester.pumpAndSettle();
    expect(line, old);
    await tester.tap(row(3));
    await tester.pumpAndSettle();
    expect(line.left, closeTo(3 * old.width, .1));
  });
}
