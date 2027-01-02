import 'package:core_widgets/cores.dart' as core show Div, Scroll, VirtualList, ScrollState;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide Table;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';

void main() {
  Widget stage(Widget child, {double width = 310, double height = 240}) {
    Components.instance = const WinComponents();
    return App(
      child: WidgetsApp(
        color: const Color(0xff0078d4),
        debugShowCheckedModeBanner: false,
        builder: (context, _) => ThemeModeProvider(
          data: const ThemeModeData(brightness: .light),
          child: Center(
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      ),
    );
  }

  testWidgets('固定轨道只关闭本层浮动条，嵌套列表保留独立滚动条', (tester) async {
    final inner = GlobalKey<core.ScrollState>();
    await tester.pumpWidget(
      stage(
        WinScrollFrame(
          child: core.Scroll(
            children: [
              SizedBox(
                height: 120,
                child: core.Scroll(key: inner, children: [const SizedBox(height: 800)]),
              ),
              const SizedBox(height: 600),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bars = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);
    // 框的独立轨道也使用 ScrollbarPainter；正文内唯一的浮动条必须属于内层。
    expect(bars, findsNWidgets(2));
    expect(find.descendant(of: find.byType(core.Scroll).first, matching: bars), findsOneWidget);
    expect(find.descendant(of: find.byKey(inner), matching: bars), findsOneWidget);
  });

  Finder step(String direction) =>
      find.byWidgetPredicate((w) => w is core.Div && w.semantics?.properties.label == '向$direction滚动');
  Finder value(String text) => find.byWidgetPredicate((w) => w is core.Div && w.child == text);
  Future<void> tap(WidgetTester t, String direction) async {
    await t.tapAt(t.getCenter(step(direction)), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  testWidgets('客户区独立替换等尺寸列表、撤掉副轴再变空，外轨解绑并归还占位', (t) async {
    final first = GlobalKey<core.ScrollState>(), second = GlobalKey<core.ScrollState>();
    final phase = ValueNotifier(0);
    addTearDown(phase.dispose);
    const empty = SizedBox.expand(key: ValueKey('empty'));
    await t.pumpWidget(
      stage(
        WinScrollFrame(
          child: ValueListenableBuilder(
            valueListenable: phase,
            builder: (_, i, _) => i == 3
                ? empty
                : core.Scroll.single(
                    key: i == 0 ? first : second,
                    overflowX: i != 2,
                    child: const SizedBox(width: 700, height: 900),
                  ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(step('右'), findsOne);
    await tap(t, '下');
    expect(first.currentState!.offset, 24);
    phase.value = 1;
    await t.pumpAndSettle();
    expect(first.currentState, isNull);
    await tap(t, '右');
    expect(second.currentState!.offset2D, const Offset(40, 0));
    phase.value = 2;
    await t.pumpAndSettle();
    expect(step('右'), findsNothing);
    expect(t.getSize(find.byKey(second)), const Size(293, 240));
    await tap(t, '下');
    expect(second.currentState!.offset, 24);
    phase.value = 3;
    await t.pumpAndSettle();
    expect(step('下'), findsNothing);
    expect(t.getSize(find.byWidget(empty)), const Size(310, 240));
  });

  testWidgets('GlobalKey 在等尺寸滚动框间移接，只有新框可操作同一 State', (t) async {
    final key = GlobalKey<core.ScrollState>();
    final list = core.Scroll.single(key: key, child: const SizedBox(height: 900));
    Widget frames(bool right) => stage(
      Row(
        children: [
          for (final side in [false, true])
            Expanded(
              child: WinScrollFrame(fixedTracks: const {.vertical}, child: side == right ? list : const SizedBox()),
            ),
        ],
      ),
    );
    await t.pumpWidget(frames(false));
    await t.pumpAndSettle();
    final state = key.currentState!;
    final first = t.getCenter(step('下'));
    await t.pumpWidget(frames(true));
    await t.pumpAndSettle();
    expect(key.currentState, same(state));
    expect(step('下'), findsOne);
    expect(t.getCenter(step('下')).dx, first.dx + 155);
    await tap(t, '下');
    expect(state.offset, 24);
  });

  testWidgets('外层本库 Scroll 不会被框内的 SDK 尺寸通知误认成客户区', (t) async {
    await t.pumpWidget(
      stage(
        core.Scroll(
          children: [
            SizedBox(
              height: 140,
              child: WinScrollFrame(child: ListView(children: const [SizedBox(height: 900)])),
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(step('下'), findsNothing);
    expect(t.getSize(find.byType(ListView)), const Size(310, 140));
  });

  testWidgets('原生滚动条：折线箭头、单像素留边、最短滑块与停用状态', (t) async {
    addTearDown(t.view.reset);
    final boundary = GlobalKey();
    for (final (ratio, side, tip) in const [
      (1.0, 17, 6),
      (1.25, 21, 7),
      (1.5, 26, 10),
      (1.75, 30, 12),
      (2.0, 34, 14),
    ]) {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(600, 380) * ratio;
      await t.pumpWidget(
        stage(
          RepaintBoundary(
            key: boundary,
            child: const WinScrollFrame(
              fixedTracks: {.vertical, .horizontal},
              child: core.Scroll(children: [SizedBox(height: 180000)]),
            ),
          ),
          width: 240,
          height: 200,
        ),
      );
      await t.pumpAndSettle();
      final image = await Pixels.read(t, boundary);
      final x = image.width - side;
      final mid = x + side ~/ 2;
      image.check(mid, tip, 0x606060);
      image.check(mid, tip + 4, 0xf0f0f0);
      image.check(mid, side - 1, 0xf0f0f0);
      image.check(mid, side, 0xcdcdcd);
      image.check(mid, 2 * side - 1, 0xcdcdcd);
      image.check(mid, 2 * side, 0xf0f0f0);
      image.check(x, side + 2, 0xffffff);
      image.check(x + 1, side + 2, 0xcdcdcd);
      image.check(image.width - 2, side + 2, 0xcdcdcd);
      image.check(image.width - 1, side + 2, 0xf0f0f0);
      final y = (200 * ratio).round() - side + side ~/ 2;
      image.check(
        side ~/ 2 -
            (ratio >= 1.5
                ? 5
                : ratio >= 1.25
                ? 4
                : 3),
        y,
        0xbfbfbf,
      );
      expect(step('左'), findsNothing);
    }
  });

  testWidgets('在反向滚动条、端点和轨道上滚轮只派发一次', (t) async {
    final controller = GlobalKey<core.ScrollState>();
    await t.pumpWidget(
      stage(
        WinScrollFrame(
          child: core.Scroll(
            initialPixels: 600,
            key: controller,
            reverse: true,
            scrollAxis: .horizontal,
            children: [const SizedBox(width: 2200)],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final end = t.getCenter(step('右'));
    Future<void> wheel(Offset position, Offset delta) async {
      await t.sendEventToBinding(PointerScrollEvent(kind: .mouse, position: position, scrollDelta: delta));
      await t.pumpAndSettle();
    }

    await wheel(end, const .new(0, 35));
    expect(controller.currentState!.offset, 565);
    await wheel(end - const Offset(72, 0), const .new(-15, 0));
    expect(controller.currentState!.offset, 580);
  });

  testWidgets('同一视口互换主副轴后，两条轨道的滑块仍只移动各自方向', (t) async {
    final key = GlobalKey<core.ScrollState>();
    Widget frame(Axis axis) => stage(
      WinScrollFrame(
        child: core.Scroll(
          key: key,
          scrollAxis: axis,
          overflowX: axis == .vertical,
          overflowY: axis == .horizontal,
          children: const [SizedBox(width: 1200, height: 900)],
        ),
      ),
    );

    await t.pumpWidget(frame(.vertical));
    await t.pumpAndSettle();
    final state = key.currentState!;
    await t.pumpWidget(frame(.horizontal));
    await t.pumpAndSettle();
    expect(key.currentState, same(state));

    Future<void> drag(String direction, Offset grab, Offset delta) async {
      final pointer = await t.startGesture(t.getCenter(step(direction)) + grab, kind: .mouse);
      await pointer.moveBy(delta);
      await t.pump();
      await pointer.up();
      await t.pumpAndSettle();
    }

    await drag('左', const .new(15, 0), const .new(60, 0));
    final x = state.offset2D.dx;
    expect(x, greaterThan(0));
    expect(state.offset2D.dy, 0);
    await drag('上', const .new(0, 15), const .new(0, 60));
    expect(state.offset2D.dy, greaterThan(0));
    expect(state.offset2D.dx, x);
  });

  testWidgets('两个方向的常驻轨道避开表头和底行，箭头与拖动命中真实表格', (t) async {
    final table = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 100; i++) {'id': i, 'title': '标题$i', 'date': '明天$i'},
      ],
      columns: const [
        TableColumn(key: 'name', prop: 'title', title: '名称', width: 300),
        TableColumn(key: 'date', prop: 'date', title: '时间', width: 200),
      ],
    );
    addTearDown(table.dispose);
    await t.pumpWidget(stage(Table(controller: table)));
    await t.pumpAndSettle();
    for (final name in ['上', '下', '左', '右']) {
      expect(step(name), findsOne, reason: name);
    }
    final rect = t.getRect(find.byType(WinScrollFrame));
    expect(t.getRect(step('上')), Rect.fromLTWH(rect.right - 17, rect.top + 30, 17, 17));
    expect(t.getRect(step('右')), Rect.fromLTWH(rect.right - 34, rect.bottom - 17, 17, 17));
    final first = t.getCenter(value('标题0'));
    await tap(t, '右');
    expect(first.dx - t.getCenter(value('标题0')).dx, closeTo(40, .5));
    await tap(t, '下');
    expect(value('标题0'), findsNothing);
    expect(t.getCenter(value('标题1')).dy, closeTo(first.dy, .5));
    await tap(t, '上');
    await tap(t, '左');
    expect(t.getCenter(value('标题0')), first);

    final v = t.getCenter(step('上')) + const Offset(0, 15);
    final drag = await t.startGesture(v, kind: PointerDeviceKind.mouse);
    await drag.moveBy(const Offset(0, 320));
    await t.pump();
    await drag.up();
    await t.pumpAndSettle();
    expect(value('标题99'), findsOne);
    expect(t.getBottomLeft(value('标题99')).dy, lessThanOrEqualTo(rect.bottom - 17));
    expect(value('标题0'), findsNothing);

    table.update(
      data: [
        {'id': 1, 'title': '少量'},
      ],
    );
    await t.pumpAndSettle();
    expect(step('上'), findsNothing);
    expect(step('右'), findsOne);
    table.setColumnWidth('name', 88);
    await t.pumpAndSettle();
    expect(step('右'), findsNothing);
    expect(value('少量'), findsOne);
  });

  testWidgets('轨道复用时按钮使用最新步长，换绑后旧读屏命令不再滚动', (t) async {
    final first = GlobalKey<core.ScrollState>();
    final second = GlobalKey<core.ScrollState>();
    Widget frame(GlobalKey<core.ScrollState> key, double distance) => stage(
      WinScrollFrame(
        verticalStep: distance,
        child: core.Scroll(key: key, children: const [SizedBox(height: 760)]),
      ),
    );
    await t.pumpWidget(frame(first, 24));
    await t.pumpAndSettle();
    final command = t.widget<core.Div>(step('下')).semantics!.properties.onTap!;
    await t.pumpWidget(frame(first, 36));
    await t.pumpAndSettle();
    command();
    expect(first.currentState!.offset, 36);
    await t.pumpWidget(frame(second, 48));
    await t.pumpAndSettle();
    command();
    expect(second.currentState!.offset, 0);
    await tap(t, '下');
    expect(second.currentState!.offset, 48);
    await t.pumpWidget(const SizedBox.shrink());
    command();
  });

  testWidgets('滚动框不创建多余的滚动位置，长按连发、换向、轨道直接定位与取消', (t) async {
    final controller = GlobalKey<core.ScrollState>();
    Widget frame(bool reverse, {int count = 60}) => stage(
      WinScrollFrame(
        child: core.Scroll(
          reverse: reverse,
          key: controller,
          children: [core.VirtualList.builder(itemExtent: 24, itemCount: count, itemBuilder: (_, i) => Text('行$i'))],
        ),
      ),
    );
    await t.pumpWidget(frame(false));
    await t.pumpAndSettle();
    expect(controller.currentState, isNotNull);
    expect(step('左'), findsNothing);
    final down = t.getCenter(step('下'));
    final hold = await t.startGesture(down, kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 520));
    expect(controller.currentState!.offset, greaterThan(24));
    await hold.cancel();
    await t.pumpAndSettle();
    final stop = controller.currentState!.offset;
    await t.pump(const Duration(milliseconds: 350));
    expect(controller.currentState!.offset, stop);
    final middle = (t.getCenter(step('上')) + down) / 2;
    final track = await t.startGesture(middle, kind: .mouse);
    expect(controller.currentState!.offset, closeTo(controller.currentState!.maxScrollExtent / 2, .01));
    await track.up();
    await t.pumpAndSettle();
    expect(controller.currentState!.offset, closeTo(controller.currentState!.maxScrollExtent / 2, .01));
    await t.pumpWidget(frame(true));
    await t.pumpAndSettle();
    final current = controller.currentState!.offset;
    await tap(t, '上');
    expect(controller.currentState!.offset, current + 24);
    await t.pumpWidget(frame(true, count: 2));
    await t.pumpAndSettle();
    expect(step('下'), findsNothing);
    await t.pumpWidget(frame(false));
    await t.pumpAndSettle();
    expect(step('上'), findsOne);
    await t.pumpWidget(stage(const WinScrollFrame(child: SizedBox.expand())));
    await t.pumpAndSettle();
    expect(step('上'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('窄视口来回改变大小，边界上的横纵条不互相撑出，内层滚动不抢外层', (t) async {
    final table = TableController(
      rowKey: 'id',
      data: [
        for (var i = 0; i < 10; i++) {'id': i, 'name': '条目$i'},
      ],
      columns: const [TableColumn(key: 'name', prop: 'name', title: '名称', width: 306)],
    );
    addTearDown(table.dispose);
    for (final size in [238.0, 250.0, 200.0, 270.0]) {
      await t.pumpWidget(stage(Table(controller: table), height: size));
      await t.pumpAndSettle();
      expect(step('上'), size < 250 ? findsOne : findsNothing);
      expect(step('右'), size < 250 ? findsOne : findsNothing);
    }
    await t.pumpWidget(
      stage(
        WinScrollFrame(
          child: core.Scroll(
            children: [
              SizedBox(height: 120, child: ListView.builder(itemCount: 100, itemBuilder: (_, i) => Text('内层$i'))),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(step('上'), findsNothing);
  });
}
