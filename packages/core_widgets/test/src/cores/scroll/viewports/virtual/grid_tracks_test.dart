import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(double width, Widget sliver, {Axis direction = .vertical, double height = 600}) => Directionality(
  textDirection: .ltr,
  child: Div(
    style: .new(alignment: .topLeft),
    child: Div(
      style: .new(width: width, height: height),
      child: Scroll(scrollAxis: direction, children: [sliver]),
    ),
  ),
);

class _Probe extends StatefulWidget {
  const _Probe(this.index, this.built, {this.height});
  final int index;
  final Set<int> built;
  final double? height;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.built.add(widget.index);
  }

  @override
  Widget build(BuildContext context) => Div(
    key: ValueKey(widget.index),
    style: .new(height: widget.height),
  );
}

Widget _spacingItem(int index) => Div(key: ValueKey(index), style: .new(height: 10));

void main() {
  testWidgets('itemWidth 按可用宽度向下取列数，间距在列数确定后扣除，至少保留一列', (tester) async {
    Widget build(double width) => _host(
      width,
      VirtualGrid(
        itemWidth: 150,
        aspectRatio: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 6,
        children: [for (var i = 0; i < 5; i++) Div(key: ValueKey(i))],
      ),
    );

    await tester.pumpWidget(build(400));
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(195, 97.5));
    expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(205, 0));
    expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(0, 103.5));

    await tester.pumpWidget(build(640));
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(152.5, 76.25));
    expect(tester.getTopLeft(find.byKey(ValueKey(4))), Offset(0, 82.25));

    await tester.pumpWidget(build(100));
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(100, 50));
    expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(0, 56));
    expect(tester.takeException(), isNull);
  });

  testWidgets('crossAxisCount 与 mainAxisExtent 给出固定格尺寸，spacing 同时作用于两个方向', (tester) async {
    await tester.pumpWidget(
      _host(
        100,
        VirtualGrid(
          crossAxisCount: 2,
          mainAxisExtent: 10,
          spacing: 4,
          children: [for (var i = 0; i < 3; i++) Div(key: ValueKey(i))],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(48, 10));
    expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(52, 0));
    expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(0, 14));
  });

  final spacingBuilders = <String, Widget Function(double?, double?)>{
    'Grid.children': (main, cross) => VirtualGrid(
      crossAxisCount: 2,
      mainAxisExtent: 10,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      children: [for (var i = 0; i < 3; i++) _spacingItem(i)],
    ),
    'Grid.builder': (main, cross) => VirtualGrid.builder(
      itemCount: 3,
      crossAxisCount: 2,
      mainAxisExtent: 10,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      itemBuilder: (context, index) => _spacingItem(index),
    ),
    'Grid.recycler': (main, cross) => VirtualGrid.recycler(
      itemCount: 3,
      crossAxisCount: 2,
      mainAxisExtent: 10,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      itemBuilder: (context, index) => _spacingItem(index.value),
    ),
    'Masonry.children': (main, cross) => VirtualMasonry(
      crossAxisCount: 2,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      children: [for (var i = 0; i < 3; i++) _spacingItem(i)],
    ),
    'Masonry.builder': (main, cross) => VirtualMasonry.builder(
      itemCount: 3,
      crossAxisCount: 2,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      itemBuilder: (context, index) => _spacingItem(index),
    ),
    'Masonry.recycler': (main, cross) => VirtualMasonry.recycler(
      itemCount: 3,
      crossAxisCount: 2,
      spacing: 4,
      mainAxisSpacing: main,
      crossAxisSpacing: cross,
      itemBuilder: (context, index) => _spacingItem(index.value),
    ),
  };
  for (final entry in spacingBuilders.entries) {
    testWidgets('${entry.key} 的 spacing 作用于双轴，显式方向间距优先', (tester) async {
      for (final (main, cross) in <(double?, double?)>[(null, null), (0, null), (null, 0), (6, 8)]) {
        await tester.pumpWidget(_host(100, entry.value(main, cross)));
        final width = (100 - (cross ?? 4)) / 2;
        expect(tester.getSize(find.byKey(ValueKey(0))), Size(width, 10));
        expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(width + (cross ?? 4), 0));
        expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(0, 10 + (main ?? 4)));
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('minCrossAxisExtent 取尽量多的列，maxCrossAxisExtent 取尽量少的列', (tester) async {
    Widget build({double? min, double? max}) => _host(
      300,
      VirtualGrid(
        minCrossAxisExtent: min,
        maxCrossAxisExtent: max,
        crossAxisSpacing: 10,
        mainAxisExtent: 20,
        children: [for (var i = 0; i < 4; i++) Div(key: ValueKey(i))],
      ),
    );

    await tester.pumpWidget(build(min: 100));
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(145, 20));
    expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(0, 20));

    await tester.pumpWidget(build(max: 100));
    expect(tester.getSize(find.byKey(ValueKey(0))).width, closeTo(280 / 3, 1e-9));
    expect(tester.getTopLeft(find.byKey(ValueKey(3))), Offset(0, 20));
  });

  testWidgets('横向 itemWidth 按物理宽高比换算行高，再按可用高度取行数', (tester) async {
    await tester.pumpWidget(
      _host(
        400,
        height: 104,
        direction: .horizontal,
        VirtualGrid(
          itemWidth: 100,
          aspectRatio: 2,
          mainAxisSpacing: 6,
          crossAxisSpacing: 4,
          children: [for (var i = 0; i < 5; i++) Div(key: ValueKey(i))],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(ValueKey(0))), Size(100, 50));
    expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(0, 54));
    expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(106, 0));
  });

  for (final recycler in [false, true]) {
    for (final padded in [false, true]) {
      testWidgets('比例格交叉轴归零时不建行，恢复后只建可见窗口 recycler=$recycler padded=$padded', (tester) async {
        final built = <int>{};
        Widget frame(bool collapsed) {
          final cross = collapsed && !padded ? 0.0 : 300.0;
          final pad = collapsed && padded ? 150.0 : 0.0;
          if (recycler) {
            return _host(
              200,
              direction: .horizontal,
              height: cross,
              VirtualGrid.recycler(
                padding: .symmetric(vertical: pad),
                scrollCacheExtent: const .pixels(0),
                crossAxisCount: 2,
                aspectRatio: 1,
                itemCount: 200,
                itemBuilder: (_, i) => _Probe(i.value, built),
              ),
            );
          }
          return _host(
            cross,
            height: 200,
            VirtualGrid.builder(
              padding: .symmetric(horizontal: pad),
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: 2,
              aspectRatio: 1,
              itemCount: 200,
              itemBuilder: (_, i) => _Probe(i, built),
            ),
          );
        }

        await tester.pumpWidget(frame(true));
        expect(built, isEmpty);
        expect(find.byKey(const ValueKey(199)), findsNothing);
        await tester.pumpWidget(frame(false));
        expect(built, {0, 1, 2, 3});
        expect(tester.getSize(find.byKey(const ValueKey(0))), const Size.square(150));
        built.clear();
        await tester.pumpWidget(frame(true));
        expect(built, isEmpty);
        expect(find.byKey(const ValueKey(199)), findsNothing);
      });
    }
  }

  for (final gap in [1.0, 4.0]) {
    testWidgets('比例格压扁后行距仍占行程，不为间隙挂载空格 gap=$gap', (tester) async {
      final built = <int>{};
      Widget frame(bool collapsed) => _host(
        300,
        height: 200,
        VirtualGrid.builder(
          padding: .symmetric(horizontal: collapsed ? 150 : 0),
          scrollCacheExtent: const .pixels(0),
          mainAxisSpacing: gap,
          crossAxisCount: 2,
          aspectRatio: 1,
          itemCount: 200,
          itemBuilder: (_, i) => _Probe(i, built),
        ),
      );
      await tester.pumpWidget(frame(true));
      final scroll = tester.state<ScrollState>(find.byType(Scroll));
      expect(scroll.maxScrollExtent, gap == 1 ? 0 : 196);
      expect(built, isEmpty);
      await tester.pumpWidget(frame(false));
      expect(built, {0, 1, 2, 3});
      expect(scroll.maxScrollExtent, 14800 + 99 * gap);
    });
  }

  testWidgets('零宽不跳过自然行高的首测和非零间距', (tester) async {
    final built = <int>{};
    await tester.pumpWidget(
      _host(
        300,
        height: 90,
        VirtualGrid.builder(
          padding: const .symmetric(horizontal: 150),
          scrollCacheExtent: const .pixels(0),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          itemCount: 200,
          itemBuilder: (_, i) => _Probe(i, built, height: 40),
        ),
      ),
    );
    expect(built, {0, 1, 2, 3});
    expect(tester.getTopLeft(find.byKey(const ValueKey(2))).dy, 50);
  });

  testWidgets('固定格尺寸的 builder 不做探测构建，远跳只构建目标窗口', (tester) async {
    final built = <int>{};
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          style: .new(alignment: .topLeft),
          child: Div(
            style: .new(width: 300, height: 600),
            child: Scroll(
              initialPixels: 10000,
              key: controller,
              children: [
                VirtualGrid.builder(
                  scrollCacheExtent: const .pixels(0),
                  itemCount: 10000,
                  crossAxisCount: 3,
                  mainAxisExtent: 100,
                  itemBuilder: (context, index) => _Probe(index, built),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // 偏移 10000 对应第 100 行；视口 600 高恰好容纳 6 行。
    expect(built, {for (var i = 300; i < 318; i++) i});
    expect(tester.getTopLeft(find.byKey(ValueKey(300))), Offset(0, 0));
    expect(controller.currentState!.maxScrollExtent, (10000 / 3).ceil() * 100.0 - 600);
  });

  testWidgets('未指定格尺寸时保持自然测量，行高取最高条目', (tester) async {
    final built = <int>{};
    await tester.pumpWidget(
      _host(
        300,
        VirtualGrid.builder(
          itemCount: 6,
          itemWidth: 100,
          spacing: 0,
          itemBuilder: (context, index) => _Probe(index, built, height: 20.0 + index * 10),
        ),
      ),
    );
    expect(tester.getTopLeft(find.byKey(ValueKey(3))), Offset(0, 40));
    expect(tester.getTopLeft(find.byKey(ValueKey(5))), Offset(200, 40));
  });

  testWidgets('瀑布流同样支持自适应列数', (tester) async {
    await tester.pumpWidget(
      _host(
        310,
        VirtualMasonry(
          itemWidth: 150,
          spacing: 10,
          children: [
            for (var i = 0; i < 3; i++)
              Div(
                key: ValueKey(i),
                style: .new(height: 40.0 + i * 20),
              ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byKey(ValueKey(0))).width, 150);
    expect(tester.getTopLeft(find.byKey(ValueKey(1))), Offset(160, 0));
    // 第三项落在较短的第一列。
    expect(tester.getTopLeft(find.byKey(ValueKey(2))), Offset(0, 50));
  });

  testWidgets('列数声明冲突或缺失时断言失败', (tester) async {
    await tester.pumpWidget(_host(300, VirtualGrid(crossAxisCount: 3, minCrossAxisExtent: 80, children: [])));
    expect(tester.takeException(), isAssertionError);
    await tester.pumpWidget(_host(300, VirtualGrid(key: ValueKey('none'), children: [])));
    expect(tester.takeException(), isAssertionError);
  });
}
