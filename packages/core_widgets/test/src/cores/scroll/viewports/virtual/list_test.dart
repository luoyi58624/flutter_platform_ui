import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult, Constraints, PaintingContext, RenderProxyBox;
import 'package:flutter_test/flutter_test.dart';

import '../../../../../support/layout.dart';
import '../../../div/support/el_finders.dart' show ElTextFinders;
import '../../../div/support/el_test_app.dart';

GlobalKey<ScrollState> _setup(WidgetTester tester, {Size? size}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size ?? .new(320, 240);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final controller = GlobalKey<ScrollState>();
  return controller;
}

Widget _page(
  GlobalKey<ScrollState> controller,
  List<Widget> slivers, {
  Axis axis = .vertical,
  bool reverse = false,
  TextDirection direction = .ltr,
}) => ElTestApp(
  home: Directionality(
    textDirection: direction,
    child: Scroll(
      key: controller,
      scrollAxis: axis,
      reverse: reverse,
      physics: .clamp,
      scrollCacheExtent: .pixels(0),
      children: slivers,
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle(.new(milliseconds: 16), .sendSemanticsUpdate, .new(seconds: 2));
  expect(tester.takeException(), isNull);
}

class _Record {
  int mounts = 0;
  int disposals = 0;
  int builds = 0;
  int layoutCalls = 0;
  int layouts = 0;
  int paints = 0;
  int hitTests = 0;
  int renderCreates = 0;
  int renderDisposals = 0;
  _ProbeItemState? state;
  _ProbeRender? render;

  (int, int, int, int, int) get work => (builds, layoutCalls, layouts, renderCreates, renderDisposals);
}

class _ProbeItem extends StatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  _ProbeItem({super.key, required this.id, required this.record, this.height = 40, this.onTap});

  final int id;
  final _Record record;
  final double height;
  final VoidCallback? onTap;

  @override
  State<_ProbeItem> createState() => _ProbeItemState();
}

class _ProbeItemState extends State<_ProbeItem> {
  @override
  void initState() {
    super.initState();
    widget.record.mounts++;
    widget.record.state = this;
  }

  @override
  Widget build(BuildContext context) {
    widget.record.builds++;
    return _LayoutProbe(
      record: widget.record,
      child: TestBox(
        width: 120,
        height: widget.height,
        child: Div(
          event: .new(onTap: widget.onTap == null ? null : (_) => widget.onTap!()),
          child: Text('条目 ${widget.id}'),
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.record.disposals++;
    super.dispose();
  }
}

class _LayoutProbe extends SingleChildRenderObjectWidget {
  // ignore: prefer_const_constructors_in_immutables
  _LayoutProbe({required this.record, required super.child});

  final _Record record;

  @override
  RenderProxyBox createRenderObject(BuildContext context) {
    record.renderCreates++;
    return record.render = _ProbeRender(record);
  }
}

class _ProbeRender extends RenderProxyBox {
  _ProbeRender(this.record);

  final _Record record;

  @override
  void layout(Constraints constraints, {bool parentUsesSize = false}) {
    // 同时记录入口与真实布局，防止相同约束的 layout 早退掩盖全量遍历。
    record.layoutCalls++;
    super.layout(constraints, parentUsesSize: parentUsesSize);
  }

  @override
  void performLayout() {
    record.layouts++;
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    record.paints++;
    super.paint(context, offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    record.hitTests++;
    return super.hitTest(result, position: position);
  }

  @override
  void dispose() {
    record.renderDisposals++;
    super.dispose();
  }
}

class _RepaintLayoutProbe extends _LayoutProbe {
  _RepaintLayoutProbe({required super.record, required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) {
    record.renderCreates++;
    return record.render = _RepaintProbeRender(record);
  }
}

class _RepaintProbeRender extends _ProbeRender {
  _RepaintProbeRender(super.record);

  @override
  bool get isRepaintBoundary => true;
}

void main() {
  testWidgets('平移窗口不再触碰已停放的保活行，释放和回访仍然有效', (tester) async {
    final controller = _setup(tester);
    final first = _Record();
    final keep = ValueNotifier(true);
    addTearDown(keep.dispose);
    await tester.pumpWidget(
      _page(controller, [
        VirtualList.builder(
          itemCount: 10000,
          addAutomaticKeepAlives: false,
          addSemanticIndexes: false,
          addRepaintBoundaries: false,
          itemBuilder: (_, index) => index == 0
              ? ValueListenableBuilder(
                  valueListenable: keep,
                  builder: (_, value, child) => KeepAlive(keepAlive: value, child: child!),
                  child: _ProbeItem(id: 0, record: first),
                )
              : const SizedBox(height: 40),
        ),
      ]),
    );
    controller.currentState!.jumpTo(800);
    await _settle(tester);
    final work = first.work;
    expect(first.state!.mounted, isTrue);
    for (final offset in [840.0, 880.0, 920.0, 880.0, 840.0]) {
      controller.currentState!.jumpTo(offset);
      await tester.pump();
    }
    expect(first.work, work);
    controller.currentState!.jumpTo(0);
    await _settle(tester);
    expect(first.mounts, 1);
    expect(first.state!.mounted, isTrue);

    controller.currentState!.jumpTo(800);
    await _settle(tester);
    keep.value = false;
    await _settle(tester);
    expect(first.disposals, 1);
  });

  testWidgets('自带重绘边界的离屏子项不会独立重画，滚回恢复绘制且不重新布局', (tester) async {
    final controller = _setup(tester);
    final records = List.generate(24, (_) => _Record());
    await tester.pumpWidget(
      _page(controller, [
        VirtualList(
          children: [
            for (var index = 0; index < records.length; index++)
              _RepaintLayoutProbe(
                record: records[index],
                child: TestBox(width: 120, height: 80, child: Text('图层 $index')),
              ),
          ],
        ),
      ]),
    );
    await _settle(tester);
    final first = records.first.render!;
    expect(first.isRepaintBoundary, isTrue);
    expect(records.first.paints, greaterThan(0), reason: '先让首项可见，确保已经建立真实图层。');
    final before = [for (final record in records) record.work];

    controller.currentState!.jumpTo(800);
    await tester.pump();
    expect(find.elText('图层 0').hitTestable(), findsNothing);
    final offscreenPaints = records.first.paints;
    first.markNeedsPaint();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(records.first.paints, offscreenPaints, reason: '离屏边界不能因旧图层仍挂接而独立重画。');
    expect([for (final record in records) record.work], before);

    controller.currentState!.jumpTo(0);
    await tester.pump();
    expect(find.elText('图层 0').hitTestable(), findsOneWidget);
    expect(records.first.paints, greaterThan(offscreenPaints), reason: '回到视口后必须绘制离屏期间积累的脏内容。');
    expect(records.first.render, same(first));
    expect([for (final record in records) record.work], before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('常驻列表与 Recycler 同视口混排，跨段往返保持状态和自然滚动范围', (tester) async {
    final controller = _setup(tester);
    final records = List.generate(3, (_) => _Record());
    final heights = [60.0, 80.0, 100.0];
    final taps = <int>[];
    var factories = 0;
    await tester.pumpWidget(
      _page(controller, [
        SizedBox(child: Div(style: .new(height: 30))),
        VirtualList(
          spacing: 10,
          children: [
            for (var index = 0; index < records.length; index++)
              _ProbeItem(key: ValueKey('混排常驻 $index'), id: index, record: records[index], height: heights[index]),
          ],
        ),
        VirtualList.recycler(
          itemCount: 30,
          maxRecycledItems: 2,
          itemBuilder: (_, index) {
            factories++;
            return TestBox(
              height: 40,
              child: ValueListenableBuilder<int>(
                valueListenable: index,
                builder: (_, value, _) => Div(
                  event: .new(onTap: (_) => taps.add(index.value)),
                  child: Text('混排回收 $value'),
                ),
              ),
            );
          },
        ),
        SizedBox(
          child: Div(key: ValueKey('混排尾部'), style: .new(height: 50)),
        ),
      ]),
    );
    await _settle(tester);
    final states = [for (final record in records) record.state];
    final renders = [for (final record in records) record.render];
    final before = [for (final record in records) record.work];
    expect(tester.getRect(find.byKey(ValueKey('混排常驻 0'))), Rect.fromLTWH(0, 30, 120, 60));
    expect(tester.getRect(find.byKey(ValueKey('混排常驻 2'))), Rect.fromLTWH(0, 190, 120, 100));
    expect(controller.currentState!.maxScrollExtent, closeTo(1300, .01));

    controller.currentState!.jumpTo(290);
    await _settle(tester);
    expect(find.elText('混排回收 0').hitTestable(), findsOneWidget);
    await tester.tapAt(.new(160, 20));
    expect(taps, [0]);
    final firstWindowFactories = factories;

    controller.currentState!.jumpTo(890);
    await _settle(tester);
    expect(find.elText('混排回收 15').hitTestable(), findsOneWidget);
    await tester.tapAt(.new(160, 20));
    expect(taps, [0, 15]);
    expect(factories, firstWindowFactories, reason: '混排不能破坏 Recycler 同类槽位的跨窗口复用。');

    controller.currentState!.jumpTo(controller.currentState!.maxScrollExtent);
    await _settle(tester);
    expect(controller.currentState!.maxScrollExtent, closeTo(1300, .01));
    expect(find.elText('混排回收 29').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byKey(ValueKey('混排尾部'))), Rect.fromLTWH(0, 190, 320, 50));

    controller.currentState!.jumpTo(0);
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('混排常驻 0'))), Rect.fromLTWH(0, 30, 120, 60));
    expect(tester.getRect(find.byKey(ValueKey('混排常驻 2'))), Rect.fromLTWH(0, 190, 120, 100));
    expect([for (final record in records) record.state], states);
    expect([for (final record in records) record.render], renders);
    expect([for (final record in records) record.work], before);
    expect(records.map((record) => record.mounts), everyElement(1));

    await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
    expect(records.map((record) => record.disposals), everyElement(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('全部子项一次挂载，普通滚动不调用子项 layout 且仅绘制命中可见项', (tester) async {
    final controller = _setup(tester);
    final records = List.generate(80, (_) => _Record());
    final keys = List.generate(80, (index) => ValueKey('常驻 $index'));
    final taps = <int>[];
    final children = [
      for (var index = 0; index < records.length; index++)
        _ProbeItem(key: keys[index], id: index, record: records[index], onTap: () => taps.add(index)),
    ];
    await tester.pumpWidget(_page(controller, [VirtualList(children: children)]));
    await _settle(tester);

    expect(find.byType(_ProbeItem, skipOffstage: false), findsNWidgets(80));
    expect(records.map((record) => record.mounts), everyElement(1));
    expect(records.map((record) => record.builds), everyElement(1));
    expect(records.map((record) => record.layouts), everyElement(greaterThan(0)));
    expect(
      [
        for (var index = 0; index < records.length; index++)
          if (records[index].paints > 0) index,
      ],
      [0, 1, 2, 3, 4, 5],
    );
    final elements = [for (final key in keys) tester.element(find.byKey(key, skipOffstage: false))];
    final states = [for (final record in records) record.state];
    final renders = [for (final record in records) record.render];
    final baseline = [for (final record in records) record.work];

    for (final scenario in [(first: 20, offset: 800.0), (first: 40, offset: 1600.0)]) {
      for (final record in records) {
        record.paints = 0;
        record.hitTests = 0;
      }
      controller.currentState!.jumpTo(scenario.offset);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect([for (final record in records) record.work], baseline, reason: '普通滚动不能再次调用任何条目的 layout 或 build。');
      expect([
        for (var index = 0; index < records.length; index++)
          if (records[index].paints > 0) index,
      ], List.generate(6, (offset) => scenario.first + offset));
      for (var index = 0; index < records.length; index++) {
        expect(tester.element(find.byKey(keys[index], skipOffstage: false)), same(elements[index]));
        expect(records[index].state, same(states[index]));
        expect(records[index].render, same(renders[index]));
      }

      await tester.tapAt(.new(60, 20));
      await tester.pump();
      expect(taps.last, scenario.first);
      final tested = [
        for (var index = 0; index < records.length; index++)
          if (records[index].hitTests > 0) index,
      ];
      expect(tested, isNotEmpty);
      expect(tested, everyElement(inInclusiveRange(scenario.first, scenario.first + 5)));
      expect([for (final record in records) record.work], baseline);
    }

    expect(taps, [20, 40]);
    await tester.pumpWidget(Div(style: .new(width: 0, height: 0)));
    expect(records.map((record) => record.disposals), everyElement(1));
    expect(records.map((record) => record.renderDisposals), everyElement(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('自然尺寸、间距和居中在 VirtualPadding 与前后区段 中保持连续几何和命中', (tester) async {
    final controller = _setup(tester);
    final keys = [ValueKey('自然一'), ValueKey('自然二'), ValueKey('自然三')];
    final taps = <int>[];
    final sizes = [Size(100, 40), Size(140, 60), Size(80, 30)];
    await tester.pumpWidget(
      _page(controller, [
        SizedBox(child: Div(style: .new(height: 20))),
        VirtualPadding(
          padding: .fromLTRB(10, 12, 14, 16),
          child: VirtualList(
            spacing: 8,
            center: true,
            children: [
              for (var index = 0; index < sizes.length; index++)
                Div(
                  key: keys[index],
                  style: .new(width: sizes[index].width, height: sizes[index].height),
                  event: .new(onTap: (_) => taps.add(index)),
                ),
            ],
          ),
        ),
        SizedBox(
          child: Div(key: ValueKey('自然后续'), style: .new(height: 100)),
        ),
      ]),
    );
    await _settle(tester);

    expect(tester.getRect(find.byKey(keys[0])), Rect.fromLTWH(108, 32, 100, 40));
    expect(tester.getRect(find.byKey(keys[1])), Rect.fromLTWH(88, 80, 140, 60));
    expect(tester.getRect(find.byKey(keys[2])), Rect.fromLTWH(118, 148, 80, 30));
    expect(tester.getRect(find.byKey(ValueKey('自然后续'))), Rect.fromLTWH(0, 194, 320, 100));
    expect(controller.currentState!.maxScrollExtent, closeTo(54, .01));
    await tester.tapAt(.new(150, 76));
    expect(taps, isEmpty, reason: '条目间距不能误命中相邻条目。');
    await tester.tapAt(tester.getCenter(find.byKey(keys[1])));
    expect(taps, [1]);

    controller.currentState!.jumpTo(54);
    await tester.pump();
    expect(tester.getRect(find.byKey(ValueKey('自然后续'))), Rect.fromLTWH(0, 140, 320, 100));
    expect(tester.getRect(find.byKey(keys[2])), Rect.fromLTWH(118, 94, 80, 30));
    await tester.tapAt(tester.getCenter(find.byKey(keys[2])));
    expect(taps, [1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL 按交叉轴起点排布，切换居中保留自然宽度和命中位置', (tester) async {
    final controller = _setup(tester);
    final taps = <int>[];
    final children = [
      Div(
        key: ValueKey('RTL 一'),
        style: .new(width: 80, height: 40),
        event: .new(onTap: (_) => taps.add(0)),
      ),
      Div(
        key: ValueKey('RTL 二'),
        style: .new(width: 120, height: 60),
        event: .new(onTap: (_) => taps.add(1)),
      ),
    ];
    Widget page(bool center) =>
        _page(controller, [VirtualList(center: center, spacing: 6, children: children)], direction: .rtl);

    await tester.pumpWidget(page(false));
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('RTL 一'))), Rect.fromLTWH(240, 0, 80, 40));
    expect(tester.getRect(find.byKey(ValueKey('RTL 二'))), Rect.fromLTWH(200, 46, 120, 60));
    await tester.tapAt(.new(260, 76));
    expect(taps, [1]);

    await tester.pumpWidget(page(true));
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('RTL 一'))), Rect.fromLTWH(120, 0, 80, 40));
    expect(tester.getRect(find.byKey(ValueKey('RTL 二'))), Rect.fromLTWH(100, 46, 120, 60));
    await tester.tapAt(.new(160, 20));
    expect(taps, [1, 0]);
  });

  testWidgets('横向反向滚动的自然尺寸、居中、变换和点击坐标一致', (tester) async {
    final controller = _setup(tester, size: .new(320, 200));
    final taps = <int>[];
    await tester.pumpWidget(
      _page(
        controller,
        [
          VirtualList(
            spacing: 5,
            center: true,
            children: [
              Div(
                key: ValueKey('反向一'),
                style: .new(width: 180, height: 50),
                event: .new(onTap: (_) => taps.add(0)),
              ),
              Div(
                key: ValueKey('反向二'),
                style: .new(width: 180, height: 70),
                event: .new(onTap: (_) => taps.add(1)),
              ),
            ],
          ),
        ],
        axis: .horizontal,
        reverse: true,
      ),
    );
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('反向一'))), Rect.fromLTWH(140, 75, 180, 50));
    expect(tester.getRect(find.byKey(ValueKey('反向二'))), Rect.fromLTWH(-45, 65, 180, 70));
    expect(controller.currentState!.maxScrollExtent, closeTo(45, .01));
    await tester.tapAt(.new(230, 100));
    await tester.tapAt(.new(45, 100));
    expect(taps, [0, 1]);

    controller.currentState!.jumpTo(35);
    await tester.pump();
    expect(tester.getRect(find.byKey(ValueKey('反向一'))), Rect.fromLTWH(175, 75, 180, 50));
    expect(tester.getRect(find.byKey(ValueKey('反向二'))), Rect.fromLTWH(-10, 65, 180, 70));
    await tester.tapAt(.new(80, 100));
    expect(taps, [0, 1, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('子项局部变高与视口变窄会更新后续位置和总范围', (tester) async {
    final controller = _setup(tester);
    final height = ValueNotifier(40.0);
    addTearDown(height.dispose);
    final resident = VirtualList(
      spacing: 8,
      children: [
        ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (_, value, _) => Div(
            key: ValueKey('动态高度'),
            style: .new(width: 120, height: value),
          ),
        ),
        Div(key: ValueKey('固定尺寸'), style: .new(width: 160, height: 50)),
        Text(
          List.filled(10, 'natural width').join(' '),
          key: ValueKey('自然换行'),
          style: .new(fontSize: 16, lineHeight: 1.25),
        ),
      ],
    );
    await tester.pumpWidget(
      _page(controller, [
        resident,
        SizedBox(
          child: Div(key: ValueKey('动态后续'), style: .new(height: 60)),
        ),
      ]),
    );
    await _settle(tester);
    final beforeTextHeight = tester.getSize(find.byKey(ValueKey('自然换行'))).height;
    expect(tester.getRect(find.byKey(ValueKey('固定尺寸'))).top, 48);
    expect(tester.getRect(find.byKey(ValueKey('自然换行'))).top, 106);

    height.value = 90;
    await _settle(tester);
    expect(tester.widget<VirtualList>(find.byWidgetPredicate((widget) => widget is VirtualList)), same(resident));
    expect(tester.getSize(find.byKey(ValueKey('动态高度'))), Size(120, 90));
    expect(tester.getRect(find.byKey(ValueKey('固定尺寸'))).top, 98);
    expect(tester.getRect(find.byKey(ValueKey('自然换行'))).top, 156);

    tester.view.physicalSize = Size(180, 240);
    await _settle(tester);
    final textRect = tester.getRect(find.byKey(ValueKey('自然换行')));
    // 页脚已被推到屏外，仍需校验它的真实布局位置。
    final footer = tester.getRect(find.byKey(ValueKey('动态后续'), skipOffstage: false));
    expect(tester.getSize(find.byKey(ValueKey('动态高度'))), Size(120, 90));
    expect(textRect.width, lessThanOrEqualTo(180));
    expect(textRect.height, greaterThan(beforeTextHeight));
    expect(textRect.top, 156);
    expect(footer.top, closeTo(textRect.bottom, .01));
    expect(controller.currentState!.maxScrollExtent, closeTo(footer.bottom - 240, .01));

    height.value = 20;
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('固定尺寸'))).top, 28);
    expect(tester.getRect(find.byKey(ValueKey('自然换行'))).top, 86);
  });

  testWidgets('增删重排保留带键子项身份，间距更新与清空重新计算范围', (tester) async {
    final controller = _setup(tester);
    final records = List.generate(4, (_) => _Record());
    final heights = [40.0, 50.0, 60.0, 70.0];
    var order = [0, 1, 2];
    var spacing = 6.0;
    Widget page() => _page(controller, [
      VirtualList(
        spacing: spacing,
        children: [
          for (final id in order) _ProbeItem(key: ValueKey('顺序 $id'), id: id, record: records[id], height: heights[id]),
        ],
      ),
    ]);
    await tester.pumpWidget(page());
    await _settle(tester);
    final retainedStates = [records[0].state, records[2].state];
    final retainedRenders = [records[0].render, records[2].render];
    final retainedElements = [
      tester.element(find.byKey(ValueKey('顺序 0'))),
      tester.element(find.byKey(ValueKey('顺序 2'))),
    ];

    order = [2, 0, 3];
    await tester.pumpWidget(page());
    await _settle(tester);
    expect(records[1].disposals, 1);
    expect(records[1].renderDisposals, 1);
    expect(records[3].mounts, 1);
    expect([records[0].state, records[2].state], retainedStates);
    expect([records[0].render, records[2].render], retainedRenders);
    expect(tester.element(find.byKey(ValueKey('顺序 0'))), same(retainedElements[0]));
    expect(tester.element(find.byKey(ValueKey('顺序 2'))), same(retainedElements[1]));
    expect(tester.getRect(find.byKey(ValueKey('顺序 2'))).top, 0);
    expect(tester.getRect(find.byKey(ValueKey('顺序 0'))).top, 66);
    expect(tester.getRect(find.byKey(ValueKey('顺序 3'))).top, 112);

    spacing = 10;
    await tester.pumpWidget(page());
    await _settle(tester);
    expect(tester.getRect(find.byKey(ValueKey('顺序 0'))).top, 70);
    expect(tester.getRect(find.byKey(ValueKey('顺序 3'))).top, 120);
    expect([records[0].state, records[2].state], retainedStates);

    order = [];
    await tester.pumpWidget(page());
    await _settle(tester);
    expect(find.byType(_ProbeItem, skipOffstage: false), findsNothing);
    expect(records.map((record) => record.disposals), everyElement(1));
    expect(controller.currentState!.maxScrollExtent, 0);
  });

  testWidgets('ensureVisible 能定位从未显示但已经挂载的远处子项', (tester) async {
    final controller = _setup(tester);
    final target = GlobalKey();
    final records = List.generate(80, (_) => _Record());
    await tester.pumpWidget(
      _page(controller, [
        VirtualList(
          children: [
            for (var index = 0; index < records.length; index++)
              _ProbeItem(key: index == 75 ? target : ValueKey(index), id: index, record: records[index]),
          ],
        ),
      ]),
    );
    await _settle(tester);
    expect(target.currentContext, isNotNull);
    expect(tester.getRect(find.byKey(target)).top, 3000);
    expect(records[75].mounts, 1);
    final before = [for (final record in records) record.work];

    await Scroll.reveal(target.currentContext!, alignment: .5, duration: .zero);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(controller.currentState!.offset, closeTo(2900, .01));
    expect(tester.getRect(find.byKey(target)), Rect.fromLTWH(0, 100, 120, 40));
    expect([for (final record in records) record.work], before);
    expect(records.map((record) => record.mounts), everyElement(1));
  });
}
