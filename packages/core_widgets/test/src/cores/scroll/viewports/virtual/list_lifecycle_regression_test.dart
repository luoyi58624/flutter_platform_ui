import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../div/support/el_finders.dart' show ElTextFinders;

Widget _host(List<Widget> slivers, {GlobalKey<ScrollState>? controller, double height = 300}) => Directionality(
  textDirection: .ltr,
  child: Div(
    style: .new(alignment: .topLeft),
    child: Div(
      style: .new(width: 300, height: height),
      child: Scroll(key: controller, children: slivers),
    ),
  ),
);

class _Tracked extends StatefulWidget {
  const _Tracked(this.label, this.log, {super.key, this.height = 10});
  final String label;
  final List<String> log;
  final double height;
  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.log.add('init ${widget.label}');
  }

  @override
  void dispose() {
    widget.log.add('dispose ${widget.label}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Div(style: .new(height: widget.height));
}

void main() {
  for (final reorder in [false, true]) {
    testWidgets('带键增删仅在键位移与通知一致时迁移实测 reorder=$reorder', (tester) async {
      final controller = GlobalKey<ScrollState>();
      final ids = List.generate(100, (i) => i);
      Widget page() => _host(controller: controller, height: 200, [
        VirtualList.builder(
          itemCount: ids.length,
          scrollCacheExtent: const .pixels(0),
          findChildIndexCallback: (key) => ids.indexOf((key as ValueKey<int>).value),
          itemBuilder: (_, i) => SizedBox(key: ValueKey(ids[i]), height: ids[i] == 5 ? 120 : 40),
        ),
      ]);
      await tester.pumpWidget(page());
      final scroll = controller.currentState!;
      for (final y in [200.0, 1800.0]) {
        scroll.jumpTo(y);
        await tester.pump();
      }
      if (reorder) {
        ids[5] = 45;
        ids[45] = 5;
      }
      final at = reorder ? 100 : 0;
      ids.insert(at, 100);
      scroll.notifyItemsInserted(at, 1);
      await tester.pumpWidget(page());
      expect((scroll.offset, scroll.maxScrollExtent), (reorder ? 1720 : 1840, 3920));
    });
  }

  testWidgets('段已挂载但还未首次布局时，后续一段发出的行定位可在本帧兑现', (tester) async {
    final controller = GlobalKey<ScrollState>();
    Future<bool>? pending;
    Widget page(bool replace) => _host(controller: controller, [
      if (replace)
        VirtualList.builder(itemCount: 100, itemExtent: 40, itemBuilder: (_, _) => const SizedBox())
      else
        const SizedBox(height: 10),
      Builder(
        builder: (context) {
          if (replace) pending ??= Scroll.of(context).jumpToIndex(20);
          return const SizedBox(height: 10);
        },
      ),
    ]);
    await tester.pumpWidget(page(false));
    await tester.pumpWidget(page(true));
    expect(await pending, isTrue);
    expect(controller.currentState!.offset, 800);
  });

  for (final keyed in [false, true]) {
    testWidgets('尾增保留自然行的估值及离窗实测，等量增删不遗留旧行高 keyed=$keyed', (tester) async {
      final controller = GlobalKey<ScrollState>();
      final ids = List.generate(100, (i) => i);
      Widget page() => _host(controller: controller, height: 200, [
        VirtualList.builder(
          itemCount: ids.length,
          scrollCacheExtent: const .pixels(0),
          findChildIndexCallback: keyed ? (key) => ids.indexOf((key as ValueKey<int>).value) : null,
          itemBuilder: (_, i) => SizedBox(key: ValueKey(ids[i]), height: ids[i] == 5 ? 120 : 40),
        ),
      ]);
      await tester.pumpWidget(page());
      final scroll = controller.currentState!;
      for (final start in [200.0, 480.0]) {
        scroll.jumpTo(start);
        await tester.pump();
        final end = scroll.maxScrollExtent;
        scroll.notifyItemsInserted(ids.length, 1);
        ids.add(ids.length);
        await tester.pumpWidget(page());
        expect((scroll.offset, scroll.maxScrollExtent), (start, end + 40));
      }
      scroll.notifyItemsRemoved(5, 1);
      ids.removeAt(5);
      scroll.notifyItemsInserted(ids.length, 1);
      ids.add(102);
      await tester.pumpWidget(page());
      expect((scroll.offset, scroll.maxScrollExtent), (360, 3880));
    });
  }

  for (final fixed in [false, true]) {
    for (final change in ['other', 'move', 'outside', 'delete']) {
      testWidgets('换序按原可见行身份保留阅读锚，删除后接续下一行 fixed=$fixed change=$change', (tester) async {
        final controller = GlobalKey<ScrollState>();
        final ids = List.generate(100, (i) => i);
        Widget page() => _host(controller: controller, height: 500, [
          VirtualList.builder(
            itemCount: ids.length,
            itemExtent: fixed ? 40 : null,
            findChildIndexCallback: (key) => ids.indexOf((key as ValueKey<int>).value),
            itemBuilder: (_, i) => SizedBox(key: ValueKey(ids[i]), height: 40),
          ),
        ]);
        await tester.pumpWidget(page());
        final scroll = controller.currentState!;
        final start = change == 'other' ? 1800.0 : 1811.0;
        scroll.jumpTo(start);
        await tester.pump();
        final before = tester.getTopLeft(find.byKey(const ValueKey(45)));
        if (change == 'delete') {
          ids.removeAt(45);
        } else if (change == 'outside') {
          ids[41] = 45;
          ids[45] = 41;
        } else {
          final other = change == 'move' ? 45 : 0;
          ids[other] = 50;
          ids[50] = other;
        }
        await tester.pumpWidget(page());
        expect(scroll.offset, change == 'move' ? start + 200 : start);
        final anchor = switch (change) {
          'delete' => 46,
          'outside' => 41,
          _ => 45,
        };
        expect(tester.getTopLeft(find.byKey(ValueKey(anchor))), before);
      });
    }
  }

  testWidgets('jumpToIndex 在 带段内留白的列表内、列表起点未到视口顶端时仍对齐目标', (tester) async {
    final scroll = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      _host(controller: scroll, [
        SizedBox(child: Div(style: .new(height: 100))),
        VirtualList.recycler(
          padding: .only(top: 50),
          scrollCacheExtent: const .pixels(0),
          itemCount: 100,
          itemBuilder: (context, index) => Div(
            style: .new(height: 40),
            child: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, value, child) => Text('item $value'),
            ),
          ),
        ),
      ]),
    );
    expect(scroll.currentState!.offset, 0);

    final done = scroll.currentState!.jumpToIndex(20);
    await tester.pump();
    await tester.pump();
    expect(await done, isTrue);
    // 列表前有 100 高的头部和 50 的顶部留白，第 20 项在列表内的起点是 800。
    expect(scroll.currentState!.offset, 950);
    expect(tester.getTopLeft(find.elText('item 20')).dy, 0);
  });

  testWidgets('builder 数量变化重新测量时，窗口内条目不会先销毁再重建', (tester) async {
    final log = <String>[];
    // 首项远高于其余条目：按首项估值得到的窗口比真实窗口小得多。
    Widget build(int count) => _host([
      VirtualList.builder(
        scrollCacheExtent: const .pixels(0),
        itemCount: count,
        itemBuilder: (context, index) => _Tracked('$index', log, height: index == 0 ? 100 : 10),
      ),
    ]);

    await tester.pumpWidget(build(50));
    expect(log, [for (var i = 0; i <= 20; i++) 'init $i']);
    log.clear();

    await tester.pumpWidget(build(51));
    expect(log, isEmpty, reason: '仍在窗口内的条目必须保留 State。');
  });

  testWidgets('builder 按 Key 重排与原地槽位撞到同一序号时，被占位的槽位正常卸载', (tester) async {
    final log = <String>[];
    Widget build(List<Widget> items) => _host([
      VirtualList.builder(
        scrollCacheExtent: const .pixels(0),
        itemCount: items.length,
        findChildIndexCallback: (key) {
          final index = items.indexWhere((item) => item.key == key);
          return index < 0 ? null : index;
        },
        itemBuilder: (context, index) => items[index],
      ),
    ]);

    await tester.pumpWidget(build([_Tracked('plain', log), _Tracked('keyed', log, key: ValueKey('keyed'))]));
    expect(log, ['init plain', 'init keyed']);
    log.clear();

    // keyed 移到序号 0，与没有 Key、留在序号 0 的 plain 冲突。
    await tester.pumpWidget(build([_Tracked('keyed', log, key: ValueKey('keyed')), _Tracked('tail', log)]));
    expect(log, containsAll(['dispose plain', 'init tail']));
    expect(log, isNot(contains('init keyed')), reason: '带 Key 的条目随 Key 移动并保留 State。');
    expect(tester.takeException(), isNull);

    log.clear();
    await tester.pumpWidget(Div());
    expect(log, unorderedEquals(['dispose keyed', 'dispose tail']));
  });
}
