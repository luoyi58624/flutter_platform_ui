import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/render.dart'
    show ItemRenderBoundary, RenderVirtualItems;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../div/support/el_finders.dart' show ElTextFinders;

class _Log {
  int created = 0;
  int disposed = 0;
}

class _Cell extends StatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  _Cell(this.index, this.log, {super.key});
  final ValueListenable<int> index;
  final _Log log;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  @override
  void initState() {
    super.initState();
    widget.log.created++;
  }

  @override
  void dispose() {
    widget.log.disposed++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: widget.index,
    builder: (_, index, _) => Div(
      style: .new(height: 30.0 + index % 3 * 20),
      child: Text('item $index', style: const .new(direction: .ltr)),
    ),
  );
}

Widget _host(Widget sliver, GlobalKey<ScrollState> controller) => Directionality(
  textDirection: .ltr,
  child: Scroll(key: controller, children: [sliver]),
);

void _size(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(360, 240);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

class _Kept extends StatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  _Kept({super.key});
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> with AutomaticKeepAliveClientMixin {
  bool keep = true;
  @override
  bool get wantKeepAlive => keep;
  void release() {
    keep = false;
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Div(style: .new(height: 50), child: Text('kept'));
  }
}

void main() {
  for (final layout in ['list', 'grid', 'masonry']) {
    testWidgets('$layout builder 响应子项自然高度变化，保留已挂载业务状态', (tester) async {
      _size(tester);
      final controller = GlobalKey<ScrollState>();
      final height = ValueNotifier(40.0);
      addTearDown(height.dispose);
      var firstBuilds = 0;
      Widget item(BuildContext context, int index) {
        if (index == 0) firstBuilds++;
        return LayoutBuilder(
          builder: (_, constraints) => index == 0
              ? ValueListenableBuilder<double>(
                  valueListenable: height,
                  builder: (_, value, _) => Div(
                    style: .new(height: value),
                    child: Text('row 0'),
                  ),
                )
              : Div(style: .new(height: 40), child: Text('row $index')),
        );
      }

      final sliver = switch (layout) {
        'list' => VirtualList.builder(
          scrollCacheExtent: const .pixels(0),
          itemCount: 1000,
          spacing: 5,
          itemBuilder: item,
        ),
        'grid' => VirtualGrid.builder(
          scrollCacheExtent: const .pixels(0),
          itemCount: 1000,
          crossAxisCount: 2,
          mainAxisSpacing: 5,
          itemBuilder: item,
        ),
        _ => VirtualMasonry.builder(
          scrollCacheExtent: const .pixels(0),
          itemCount: 1000,
          crossAxisCount: 2,
          mainAxisSpacing: 5,
          itemBuilder: item,
        ),
      };
      await tester.pumpWidget(_host(sliver, controller));
      final first = tester.element(find.elText('row 0'));
      final next = find.elText(layout == 'list' ? 'row 1' : 'row 2');
      expect(tester.getTopLeft(next).dy, 45);
      height.value = 100;
      await tester.pump();
      expect(tester.getTopLeft(next).dy, 105);
      expect(tester.element(find.elText('row 0')), same(first));
      expect(firstBuilds, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final layout in ['list', 'grid', 'masonry']) {
    for (final mode in ['children', 'builder', 'recycler']) {
      testWidgets('$layout $mode 生命周期、自然尺寸与远跳', (tester) async {
        _size(tester);
        final controller = GlobalKey<ScrollState>();
        final log = _Log();
        Widget item(BuildContext context, int i) => _Cell(AlwaysStoppedAnimation(i), log, key: ValueKey(i));
        Widget recycled(BuildContext context, ValueListenable<int> i) => _Cell(i, log);
        final sliver = switch ((layout, mode)) {
          ('list', 'children') => VirtualList(
            spacing: 5,
            children: List.generate(1000, (i) => _Cell(AlwaysStoppedAnimation(i), log, key: ValueKey(i))),
          ),
          ('list', 'builder') => VirtualList.builder(
            scrollCacheExtent: const .pixels(0),
            itemCount: 1000,
            itemBuilder: item,
            spacing: 5,
          ),
          ('list', _) => VirtualList.recycler(
            scrollCacheExtent: const .pixels(0),
            itemCount: 1000,
            itemBuilder: recycled,
            spacing: 5,
          ),
          ('grid', 'children') => VirtualGrid(
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            children: List.generate(1000, (i) => _Cell(AlwaysStoppedAnimation(i), log, key: ValueKey(i))),
          ),
          ('grid', 'builder') => VirtualGrid.builder(
            scrollCacheExtent: const .pixels(0),
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            itemCount: 1000,
            itemBuilder: item,
          ),
          ('grid', _) => VirtualGrid.recycler(
            scrollCacheExtent: const .pixels(0),
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            itemCount: 1000,
            itemBuilder: recycled,
          ),
          (_, 'children') => VirtualMasonry(
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            children: List.generate(1000, (i) => _Cell(AlwaysStoppedAnimation(i), log, key: ValueKey(i))),
          ),
          (_, 'builder') => VirtualMasonry.builder(
            scrollCacheExtent: const .pixels(0),
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            itemCount: 1000,
            itemBuilder: item,
          ),
          _ => VirtualMasonry.recycler(
            scrollCacheExtent: const .pixels(0),
            crossAxisCount: 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 8,
            itemCount: 1000,
            itemBuilder: recycled,
          ),
        };
        await tester.pumpWidget(_host(sliver, controller));
        expect(tester.takeException(), isNull);
        final created = log.created;
        expect(created, mode == 'children' ? 1000 : lessThan(30));
        if (layout == 'list') expect(tester.getTopLeft(find.elText('item 1')).dy, 35);
        if (layout == 'grid') expect(tester.getTopLeft(find.elText('item 2')).dy, 55);
        if (layout == 'masonry') expect(tester.getTopLeft(find.elText('item 2')).dy, 35);
        controller.currentState!.jumpTo(10000);
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (mode == 'builder') {
          expect(log.disposed, greaterThan(0));
          expect(log.created, lessThan(70), reason: '远跳只构建新窗口，不能构建全部前置子项。');
        } else {
          expect(log.disposed, 0);
          if (mode == 'children') expect(log.created, created);
        }
        controller.currentState!.jumpTo(0);
        await tester.pump();
        await tester.pump();
        expect(find.elText('item 0'), findsOneWidget);
        expect(tester.getTopLeft(find.elText('item 0')).dy, closeTo(0, .01));
        await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
        expect(log.disposed, log.created);
      });
    }
  }

  for (final kind in ['list', 'grid', 'masonry']) {
    for (final mode in ['children', 'builder', 'recycler']) {
      testWidgets('$kind $mode 重绘和语义开关可关闭，只有 children 常驻', (tester) async {
        _size(tester);
        final controller = GlobalKey<ScrollState>();
        Widget item(BuildContext context, int index) => Div(style: .new(height: 50), child: Text('cell $index'));
        Widget recycled(BuildContext context, ValueListenable<int> index) =>
            ValueListenableBuilder<int>(valueListenable: index, builder: (context, value, _) => item(context, value));
        Widget content(bool enabled) {
          final children = List.generate(3, (index) => Div(style: .new(height: 50), child: Text('cell $index')));
          return switch ((kind, mode)) {
            ('list', 'children') => VirtualList(
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
              children: children,
            ),
            ('list', 'builder') => VirtualList.builder(
              scrollCacheExtent: const .pixels(0),
              itemCount: 3,
              itemBuilder: item,
              addAutomaticKeepAlives: enabled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
            ('list', _) => VirtualList.recycler(
              scrollCacheExtent: const .pixels(0),
              itemCount: 3,
              itemBuilder: recycled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
            ('grid', 'children') => VirtualGrid(
              crossAxisCount: 2,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
              children: children,
            ),
            ('grid', 'builder') => VirtualGrid.builder(
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: 2,
              itemCount: 3,
              itemBuilder: item,
              addAutomaticKeepAlives: enabled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
            ('grid', _) => VirtualGrid.recycler(
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: 2,
              itemCount: 3,
              itemBuilder: recycled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
            (_, 'children') => VirtualMasonry(
              crossAxisCount: 2,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
              children: children,
            ),
            (_, 'builder') => VirtualMasonry.builder(
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: 2,
              itemCount: 3,
              itemBuilder: item,
              addAutomaticKeepAlives: enabled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
            _ => VirtualMasonry.recycler(
              scrollCacheExtent: const .pixels(0),
              crossAxisCount: 2,
              itemCount: 3,
              itemBuilder: recycled,
              addRepaintBoundaries: enabled,
              addSemanticIndexes: enabled,
            ),
          };
        }

        for (final enabled in [true, false, true]) {
          final sliver = content(enabled);
          await tester.pumpWidget(_host(sliver, controller));
          final root = find.byWidget(sliver);
          expect(tester.renderObject<RenderVirtualItems>(root).source.mountsAll, mode == 'children');
          final boxes = <RenderObject>[];
          tester.renderObject(root).visitChildren(boxes.add);
          expect(boxes, hasLength(3));
          expect(boxes.whereType<ItemRenderBoundary>().map((box) => box.index).nonNulls, enabled ? [0, 1, 2] : isEmpty);
          bool hasBoundary(RenderObject box) {
            if (box.isRepaintBoundary) return true;
            var found = false;
            box.visitChildren((child) {
              found |= hasBoundary(child);
            });
            return found;
          }

          expect(boxes.every((box) => hasBoundary(box) == enabled), isTrue);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  for (final keepAlive in [false, true]) {
    testWidgets('builder KeepAlive=$keepAlive 保活、回访和主动释放', (tester) async {
      _size(tester);
      final controller = GlobalKey<ScrollState>();
      final sliver = VirtualList.builder(
        scrollCacheExtent: const .pixels(0),
        itemCount: 100,
        addAutomaticKeepAlives: keepAlive,
        itemBuilder: (_, index) => index == 0 ? _Kept() : Div(style: .new(height: 50)),
      );
      await tester.pumpWidget(_host(sliver, controller));
      final state = tester.state<_KeptState>(find.byType(_Kept));
      controller.currentState!.jumpTo(1000);
      await tester.pump();
      expect(state.mounted, keepAlive);
      controller.currentState!.jumpTo(0);
      await tester.pump();
      expect(identical(tester.state(find.byType(_Kept)), state), keepAlive);
      if (keepAlive) {
        controller.currentState!.jumpTo(1000);
        await tester.pump();
        state.release();
        await tester.pump();
        await tester.pump();
        expect(state.mounted, isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('separated 自然分隔符、无尾间隔与业务语义索引', (tester) async {
    _size(tester);
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      _host(
        VirtualList.separated(
          scrollCacheExtent: const .pixels(0),
          itemCount: 3,
          itemBuilder: (_, i) => Div(style: .new(height: 30), child: Text('row $i')),
          separatorBuilder: (_, i) => Div(
            style: .new(height: 7.0 + i),
            child: Text('separator $i'),
          ),
        ),
        controller,
      ),
    );
    expect(tester.getTopLeft(find.elText('row 1')).dy, 37);
    expect(tester.getTopLeft(find.elText('row 2')).dy, 75);
    expect(find.elText('separator 2'), findsNothing);
    final indices = <int>[];
    tester.renderObject(find.byType(VirtualList)).visitChildren((box) {
      final index = (box as ItemRenderBoundary).index;
      if (index != null) indices.add(index);
    });
    expect(indices, [0, 1, 2]);
  });

  testWidgets('builder 保留显式 KeepAlive，重排后跟随业务 Key', (tester) async {
    _size(tester);
    final controller = GlobalKey<ScrollState>();
    final ids = List.generate(100, (i) => i);
    Widget content() => _host(
      VirtualList.builder(
        scrollCacheExtent: const .pixels(0),
        itemCount: ids.length,
        findChildIndexCallback: (key) => ids.indexOf((key as ValueKey<int>).value),
        itemBuilder: (_, i) =>
            ids[i] == 0 ? _Kept(key: ValueKey(0)) : Div(key: ValueKey(ids[i]), style: .new(height: 50)),
      ),
      controller,
    );
    await tester.pumpWidget(content());
    final state = tester.state(find.byType(_Kept));
    controller.currentState!.jumpTo(1000);
    await tester.pump();
    expect(state.mounted, isTrue);
    controller.currentState!.jumpTo(0);
    await tester.pump();
    expect(tester.state(find.byType(_Kept)), same(state));
    ids[0] = 1;
    ids[1] = 0;
    await tester.pumpWidget(content());
    expect(tester.state(find.byType(_Kept)), same(state));
    expect(tester.getTopLeft(find.elText('kept')).dy, 50);
    expect(tester.takeException(), isNull);
  });
}
