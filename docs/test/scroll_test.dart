import 'package:core_widgets/cores.dart'
    show Div, Editable, EditableState, Scroll, ScrollState;
import 'package:docs/preview.g.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(Object text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text);
  Future<void> show(WidgetTester t, String id) async {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    await t.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(
            width: 232,
            height: entry.preview.size!.height - 48,
            child: entry.build(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(label(text));
    await t.pumpAndSettle();
  }

  testWidgets('普通滚动两条轴互不干扰，ScrollState 可立即回到开头', (t) async {
    await show(t, 'scrollBasic');
    final states = t.stateList<ScrollState>(find.byType(Scroll)).toList();
    await t.drag(find.byType(Scroll).first, const .new(0, -75));
    await t.pumpAndSettle();
    expect(states.first.offset, greaterThan(0));
    expect(states.last.offset, 0);
    await t.drag(find.byType(Scroll).last, const .new(-110, 0));
    await t.pumpAndSettle();
    expect(states.last.offset, greaterThan(0));

    await show(t, 'scrollPosition');
    final driver = t.state<ScrollState>(find.byType(Scroll));
    await tap(t, 'End');
    expect(driver.offset, driver.maxScrollExtent);
    expect(driver.offset, greaterThan(0));
    await tap(t, 'Top');
    expect(driver.offset, 0);
  });

  testWidgets('整段文字只在超过上限时滚动，切回短文位置归零', (t) async {
    await show(t, 'scrollSingle');
    final view = find.byType(Scroll);
    final p = t.state<ScrollState>(view);
    expect(t.getSize(view).height, lessThan(160));
    expect(p.maxScrollExtent, 0);
    await tap(t, '16 lines');
    expect(t.getSize(view).height, 160);
    await t.drag(view, const .new(0, -96));
    await t.pumpAndSettle();
    expect(p.offset, greaterThan(0));
    await tap(t, '2 lines');
    expect(p.offset, 0);
  });

  testWidgets('自定义视口缩放保持可见格锚点，格子按新位置响应点击', (t) async {
    await show(t, 'scrollBoard');
    final view = find.byType(Scroll);
    final state = t.state<ScrollState>(view);
    expect(state.viewportDimension, 500);
    expect(state.maxScrollExtent, 1300);
    await state.scrollTo(x: 80, y: 120);
    await t.pump();
    final start = t.getTopLeft(label('C4'));
    await tap(t, 'Zoom in');
    expect(state.offset2D, const Offset(120, 180));
    expect(t.getTopLeft(label('C4')), start);
    expect(t.getSize(label('C4')), const Size.square(60));
    await tap(t, 'C4');
    expect(state.offset2D, Offset.zero);
  });

  testWidgets('远跳九万行，切换网格，复用行显示新序号', (t) async {
    await show(t, 'scrollList');
    expect(label('Row 1').hitTestable(), findsNWidgets(2));
    await tap(t, 'Jump 90k');
    expect(label('Row 90000').hitTestable(), findsOneWidget);
    expect(label('Row 1'), findsOneWidget);
    await show(t, 'scrollTiles');
    expect(t.getSize(label('1')).height, 64);
    await tap(t, 'Masonry');
    expect(
      t.getSize(label('1')).height,
      lessThan(t.getSize(label('2')).height),
    );
    await show(t, 'scrollRecycle');
    final view = t.state<ScrollState>(find.byType(Scroll));
    view.jumpTo(20000);
    await t.pump();
    expect(label('Group 101').hitTestable(), findsOneWidget);
    expect(label('Item 401').hitTestable(), findsOneWidget);
  });

  testWidgets('双轴按钮分别平移一格，不重置另一轴', (t) async {
    await show(t, 'scrollAxes');
    final cell = label('B2');
    final start = t.getTopLeft(cell);
    await tap(t, 'Right');
    expect(t.getTopLeft(cell), start - const Offset(96, 0));
    await tap(t, 'Down');
    expect(t.getTopLeft(cell), start - const Offset(96, 44));
  });

  testWidgets('双轴示例斜拖两行，两条滑块都明显离开起点', (t) async {
    await show(t, 'scrollAxes');
    final view = find.byType(Scroll);
    final size = t.getSize(view);
    final drag = await t.startGesture(t.getCenter(view));
    await drag.moveBy(const .new(-96, -88));
    await t.pump();
    await t.pump(const .new(milliseconds: 200));

    // 按滑块实际绘制的矩形检查，避免触摸热区扩展到轨道起点。
    final bars = t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.foregroundPainter)
        .whereType<ScrollbarPainter>();
    bool onThumb(Offset point) =>
        bars.any((bar) => bar.hitTestOnlyThumbInteractive(point, .mouse));
    expect(onThumb(.new(size.width - 2, 2)), isFalse);
    expect(onThumb(.new(size.width - 2, 12)), isTrue);
    expect(onThumb(.new(2, size.height - 2)), isFalse);
    expect(onThumb(.new(30, size.height - 2)), isTrue);
    await drag.up();
    await t.pumpAndSettle();
  });

  testWidgets('编辑器可以横移长行，换行模式保留刚刚写入的内容', (t) async {
    await show(t, 'scrollEditor');
    final editor = t.state<EditableState>(find.byType(Editable));
    final axes = t.state<ScrollState>(find.byType(Scroll));
    expect(axes.widget.scrollAxis, Axis.vertical);
    expect(axes.widget.overflowX, isTrue);
    await axes.scrollTo(x: 80, y: 80);
    expect(axes.offset2D, const Offset(80, 80));
    await tap(t, 'Line start');
    expect(axes.offset2D, const Offset(0, 80));
    final selection = editor.selection;
    await tap(t, 'Line 80');
    final line = editor.rectAtOffset(
      editor.text.indexOf('80    '),
      global: true,
    );
    expect(t.getRect(find.byType(Editable)).overlaps(line!), isTrue);
    expect(editor.selection, selection);
    editor.insertText('Updated', range: const .collapsed(0));
    await t.pump();
    await tap(t, 'Wrap');
    expect(t.widget<Scroll>(find.byType(Scroll)).overflowX, isFalse);
    expect(
      t.state<EditableState>(find.byType(Editable)).text,
      startsWith('Updated'),
    );
    expect(editor.scrollState, same(axes));
    expect(axes.offset2D.dx, 0);
  });

  testWidgets('表头和编号列保持固定，按行键直接找到第 500 行', (t) async {
    await show(t, 'scrollTable');
    final axes = t.state<ScrollState>(find.byType(Scroll));
    final origin = t.getTopLeft(label('ID'));
    final goal = t.getTopLeft(label('Goal'));
    final jan = t.getTopLeft(label('M1'));
    await axes.scrollTo(x: 64);
    await t.pumpAndSettle();
    expect(t.getTopLeft(label('ID')), origin);
    expect(t.getTopLeft(label('M1')), jan - const Offset(64, 0));
    await axes.scrollTo(x: 520);
    await t.pumpAndSettle();
    final june = t.getTopLeft(label('M6'));
    await tap(t, 'ID 500');
    expect(t.getTopLeft(label('ID')), origin);
    expect(t.getTopLeft(label('Goal')), goal);
    expect(t.getTopLeft(label('M6')), june);
    expect(t.getTopLeft(label(5012)), june + const Offset(0, 36));
    expect(t.getTopLeft(label(5006)), june + const Offset(0, 72));
    expect(axes.maxScrollExtent, 35856);
    expect(axes.offset2D, const Offset(520, 17964));
    await tap(t, 'ID 1');
    expect(axes.offset2D, const Offset(520, 0));
  });

  testWidgets('手动刷新、下一页和页头协作各自可操作', (t) async {
    await show(t, 'scrollRefresh');
    final state = t.state<ScrollState>(find.byType(Scroll));
    expect(state.widget.refresher, isNull);
    expect(state.widget.key, isA<GlobalKey<ScrollState>>());
    await t.tap(label('Refresh'));
    await t.pump();
    final pending = state.showRefresh();
    await t.tap(label('Refresh'));
    expect(state.showRefresh(), same(pending));
    await t.pump(const .new(seconds: 1));
    await t.pumpAndSettle();
    await pending;
    expect(t.state<ScrollState>(find.byType(Scroll)), same(state));
    expect(label('New post 1'), findsOneWidget);
    expect(label('New post 2'), findsNothing);
    await show(t, 'scrollPages');
    await tap(t, 'Next');
    expect(label('Page 2').hitTestable(), findsOneWidget);
    await show(t, 'scrollNested');
    final width = t.getSize(find.byType(Scroll)).width;
    expect(t.getSize(label('Title')), Size(width, 88));
    final drag = await t.startGesture(t.getCenter(find.byType(Scroll)));
    await drag.moveBy(const .new(0, -90));
    await t.pump();
    expect(t.getSize(label('Title')), Size(width, 36));
    expect(t.state<ScrollState>(find.byType(Scroll)).offset, greaterThan(0));
    await drag.up();
    await t.pumpAndSettle();
  });
}
