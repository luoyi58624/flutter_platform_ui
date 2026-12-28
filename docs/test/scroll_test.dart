import 'package:core_widgets/cores.dart'
    show Div, Editable, EditableState, Scroll, ScrollScope, TwoAxisScroll;
import 'package:docs/preview.g.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) =>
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

  testWidgets('普通滚动两条轴互不干扰，控制器可立即回到开头', (t) async {
    await show(t, 'scrollBasic');
    final scopes = t.widgetList<ScrollScope>(find.byType(ScrollScope)).toList();
    await t.drag(find.byType(Scroll).first, const .new(0, -75));
    await t.pumpAndSettle();
    expect(scopes.first.main.pixels, greaterThan(0));
    expect(scopes.last.main.pixels, 0);
    await t.drag(find.byType(Scroll).last, const .new(-110, 0));
    await t.pumpAndSettle();
    expect(scopes.last.main.pixels, greaterThan(0));

    await show(t, 'scrollPosition');
    final driver = t.widget<Scroll>(find.byType(Scroll)).controller!;
    await tap(t, '滚到末尾');
    expect(driver.offset, driver.position.maxScrollExtent);
    expect(driver.offset, greaterThan(0));
    await tap(t, '回到开头');
    expect(driver.offset, 0);
  });

  testWidgets('在同一页向下拖，安卓拉伸画面，iOS 移动正文', (t) async {
    await show(t, 'scrollPhysics');
    final lists = find.byType(Scroll);
    final axes = t.widgetList<ScrollScope>(find.byType(ScrollScope)).toList();
    for (var i = 0; i < 2; i++) {
      final drag = await t.startGesture(t.getCenter(lists.at(i)));
      await drag.moveBy(const .new(0, 64));
      await t.pump();
      final stretch = t.widget<StretchEffect>(find.byType(StretchEffect));
      expect(stretch.stretchStrength, i == 0 ? isPositive : isZero);
      expect(axes[i].main.pixels, i == 0 ? isZero : isNegative);
      await drag.up();
      await t.pumpAndSettle();
      expect(axes[i].main.pixels, 0);
    }
  });

  testWidgets('整段文字只在超过上限时滚动，切回短文位置归零', (t) async {
    await show(t, 'scrollSingle');
    final view = find.byType(Scroll);
    final p = t.widget<ScrollScope>(find.byType(ScrollScope)).main;
    expect(t.getSize(view).height, lessThan(160));
    expect(p.maxScrollExtent, 0);
    await tap(t, '十六行文字');
    expect(t.getSize(view).height, 160);
    await t.drag(view, const .new(0, -96));
    await t.pumpAndSettle();
    expect(p.pixels, greaterThan(0));
    await tap(t, '两行文字');
    expect(p.pixels, 0);
  });

  testWidgets('远跳九万行，切换网格，复用行显示新序号', (t) async {
    await show(t, 'scrollList');
    expect(label('第 1 行').hitTestable(), findsNWidgets(2));
    await tap(t, '第 9 万行');
    expect(label('第 90000 行').hitTestable(), findsOneWidget);
    expect(label('第 1 行'), findsOneWidget);
    await show(t, 'scrollTiles');
    expect(t.getSize(label('1')).height, 64);
    await tap(t, '瀑布流');
    expect(
      t.getSize(label('1')).height,
      lessThan(t.getSize(label('2')).height),
    );
    await show(t, 'scrollRecycle');
    final view = t.widget<ScrollScope>(find.byType(ScrollScope));
    view.main.jumpTo(20000);
    await t.pump();
    expect(label('第 101 组').hitTestable(), findsOneWidget);
    expect(label('条目 401').hitTestable(), findsOneWidget);
  });

  testWidgets('双轴按钮分别平移一格，不重置另一轴', (t) async {
    await show(t, 'scrollAxes');
    final cell = label('B2');
    final start = t.getTopLeft(cell);
    await tap(t, '向右 1 列');
    expect(t.getTopLeft(cell), start - const Offset(96, 0));
    await tap(t, '向下 1 行');
    expect(t.getTopLeft(cell), start - const Offset(96, 44));
  });

  testWidgets('编辑器可以横移长行，换行模式保留刚刚写入的内容', (t) async {
    await show(t, 'scrollEditor');
    final editor = t.state<EditableState>(find.byType(Editable));
    final axes = t.widget<TwoAxisScroll>(find.byType(TwoAxisScroll));
    for (final axis in [axes.verticalController!, axes.horizontalController!]) {
      axis.jumpTo(80);
      expect(axis.offset, 80);
    }
    editor.insertText('改好了', range: const .collapsed(0));
    await t.pump();
    await tap(t, '自动换行');
    expect(find.byType(TwoAxisScroll), findsNothing);
    expect(
      t.state<EditableState>(find.byType(Editable)).text,
      startsWith('改好了'),
    );
  });

  testWidgets('表头和编号列保持固定，按行键直接找到第 500 行', (t) async {
    await show(t, 'scrollTable');
    final axes = t.widget<TwoAxisScroll>(find.byType(TwoAxisScroll));
    final origin = t.getTopLeft(label('编号'));
    final jan = t.getTopLeft(label('1 月'));
    axes.horizontalController!.jumpTo(64);
    await t.pumpAndSettle();
    expect(t.getTopLeft(label('编号')), origin);
    expect(t.getTopLeft(label('1 月')), jan - const Offset(64, 0));
    await tap(t, '编号 500');
    expect(t.getTopLeft(label('编号')), origin);
    expect(axes.verticalController!.offset, greaterThan(16000));
    expect(axes.horizontalController!.offset, 64);
  });

  testWidgets('手动刷新、下一页和页头协作各自可操作', (t) async {
    await show(t, 'scrollRefresh');
    await t.tap(label('刷新'));
    await t.pump();
    await t.tap(label('刷新'));
    await t.pump(const .new(seconds: 1));
    await t.pumpAndSettle();
    expect(label('新消息 1'), findsOneWidget);
    expect(label('新消息 2'), findsNothing);
    await show(t, 'scrollPages');
    await tap(t, '下一页');
    expect(label('第 2 页').hitTestable(), findsOneWidget);
    await show(t, 'scrollNested');
    final width = t.getSize(find.byType(Scroll)).width;
    expect(t.getSize(label('标题')), Size(width, 88));
    final drag = await t.startGesture(t.getCenter(find.byType(Scroll)));
    await drag.moveBy(const .new(0, -90));
    await t.pump();
    expect(t.getSize(label('标题')), Size(width, 36));
    expect(
      t.widget<ScrollScope>(find.byType(ScrollScope)).main.pixels,
      greaterThan(0),
    );
    await drag.up();
    await t.pumpAndSettle();
  });
}
