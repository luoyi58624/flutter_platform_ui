import 'package:core_widgets/cores.dart'
    show Div, Scroll, ScrollState, VirtualGrid, VirtualList;
import 'package:docs/examples/scroll/performance.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder label(String text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text);

  const list = ScrollPerformance.list();
  const grid = ScrollPerformance.grid();
  for (final (example, native, segment, first, last) in [
    (list, ListView, VirtualList, 'Row 1', 'Row 28'),
    (grid, GridView, VirtualGrid, '#1', '#55'),
  ]) {
    testWidgets('滚动基准 $native：依次滚动、分开计时，重测清空上一轮', (t) async {
      // 预览宽度 280、高度 480，四边各有 24 像素的内边距。
      await t.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(width: 232, height: 432, child: example),
          ),
        ),
      );
      final left = find.byType(native);
      final right = find.byType(Scroll);
      final flutter = t.widget<ScrollView>(left).controller!;
      final scroll = t.state<ScrollState>(right);
      expect(find.byType(segment), findsOneWidget);
      expect(t.getSize(left), t.getSize(right));
      expect(find.text(first).hitTestable(), findsNWidgets(2));
      final milliseconds = RegExp(r'^\d+\.\d{3} ms$');
      final times = find.byWidgetPredicate(
        (w) => w is Div && milliseconds.hasMatch(w.child.toString()),
      );
      expect(times, findsNothing);

      await t.tap(label('Run'));
      for (var i = 0; i < 108; i++) {
        await t.pump(const .new(milliseconds: 16));
      }
      expect(flutter.offset, 1296);
      expect(scroll.offset, 0);
      expect(times, findsNothing);
      await t.pump(const .new(milliseconds: 16));
      expect(t.widget<Div>(label('2/2 · Scroll')).disabled, isTrue);
      expect(flutter.offset, 1296);
      expect(scroll.offset, 12);
      expect(label('96'), findsOneWidget);
      expect(times, findsNWidgets(3));

      await t.pumpAndSettle();
      expect(scroll.offset, flutter.offset);
      expect(find.text(last).hitTestable(), findsNWidgets(2));
      expect(label('96'), findsNWidgets(2));
      expect(times, findsNWidgets(6));
      // 真实耗时随机器变化，只核对每列的最小值、平均值和最大值关系。
      final ms = t
          .widgetList<Div>(times)
          .map((cell) => double.parse(cell.child.toString().split(' ').first))
          .toList();
      for (final i in [0, 1]) {
        expect(ms[i + 2], inInclusiveRange(ms[i], ms[i + 4]));
      }

      await t.tap(label('Run'));
      await t.pump();
      expect(flutter.offset, 12);
      expect(scroll.offset, 0);
      expect(times, findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('滚动基准：同页预览不重叠计时，中途卸载后允许另一组启动', (t) async {
    Future<void> page({required bool showList}) => t.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Row(
          children: [
            Expanded(child: showList ? list : const SizedBox.shrink()),
            const Expanded(child: grid),
          ],
        ),
      ),
    );

    await page(showList: true);
    await t.tap(label('Run').first);
    await t.pump();
    expect(t.widget<Div>(label('Wait')).disabled, isTrue);
    expect(label('1/2 · Flutter'), findsOneWidget);
    await page(showList: false);
    await t.pumpAndSettle();
    expect(t.widget<Div>(label('Run')).disabled, isFalse);
    await t.tap(label('Run'));
    await t.pump();
    expect(t.widget<GridView>(find.byType(GridView)).controller!.offset, 12);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
  });
}
