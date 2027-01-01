import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == value);
  Finder numbers() => find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.selected != null);
  Future<void> key(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  testWidgets('旧翻页操作不能选中缩减后的越界页，隐藏的上一页按钮不能替下一页提交', (t) async {
    final hits = <int>[];
    Widget pager(int count) => WinStage.build(WinPagerControl(pageCount: count, selectedIndex: 0, onChanged: hits.add));
    await t.pumpWidget(pager(3));
    final third = t.widget<Div>(label('第 3 页，共 3 页')).semantics!.properties.onTap!;
    await t.pumpWidget(pager(2));
    third();
    expect(hits, isEmpty);

    Widget flip(int index) => WinStage.build(
      SizedBox(
        height: 140,
        child: WinFlipView(
          itemCount: 3,
          selectedIndex: index,
          onChanged: hits.add,
          itemBuilder: (_, _) => const SizedBox.expand(),
        ),
      ),
    );
    await t.pumpWidget(flip(1));
    await t.pumpAndSettle();
    final previous = t.widget<Div>(label('上一页')).semantics!.properties.onTap!;
    await t.pumpWidget(flip(0));
    await t.pumpAndSettle();
    previous();
    expect(hits, isEmpty);
  });

  testWidgets('百万页只创建可见槽；省略号、首尾、方向键、跳组和重复点击', (t) async {
    const count = 1000000;
    var value = 500000;
    final calls = <int>[];
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (context, set) => WinPagerControl(
            pageCount: count,
            selectedIndex: value,
            onChanged: (next) => set(() {
              calls.add(next);
              value = next;
            }),
          ),
        ),
        width: 700,
      ),
    );
    expect(numbers(), findsNWidgets(5));
    expect(label('第 1 页，共 1000000 页'), findsOne);
    expect(label('第 1000000 页，共 1000000 页'), findsOne);
    await t.tap(label('跳到第 500006 页'));
    await t.pumpAndSettle();
    expect(value, 500005);
    await key(t, .pageUp);
    expect(value, 500000);
    await key(t, .home);
    await key(t, .arrowLeft);
    expect(value, 0);
    await t.tap(label('第 1 页，共 1000000 页'));
    await t.pumpAndSettle();
    await key(t, .arrowRight);
    await key(t, .end);
    expect(calls, [500005, 500000, 0, 1, count - 1]);
    expect(t.widget<Div>(label('下一页')).semantics!.properties.onTap, isNull);
  });

  testWidgets('圆点分页在 RTL 和垂直布局中按视觉顺序前进；只读和空数据不接受输入', (t) async {
    var value = 3;
    Widget stage(Axis axis, {bool disabled = false, int count = 12}) => WinStage.build(
      SizedBox(
        height: 156,
        child: StatefulBuilder(
          builder: (context, set) => WinPipsPager(
            orientation: axis,
            pageCount: count,
            selectedIndex: count == 0 ? 0 : value,
            autofocus: true,
            onChanged: disabled ? null : (next) => set(() => value = next),
          ),
        ),
      ),
      width: 150,
      rtl: true,
      dark: true,
    );
    await t.pumpWidget(stage(.horizontal));
    await t.pumpAndSettle();
    expect(numbers(), findsNWidgets(5));
    await key(t, .arrowLeft);
    expect(value, 4);
    await t.pumpWidget(stage(.vertical));
    await key(t, .arrowDown);
    expect(value, 5);
    await t.tap(label('第 4 页，共 12 页'));
    await t.pumpAndSettle();
    expect(value, 3);
    await t.pumpWidget(stage(.vertical, disabled: true));
    await t.tap(label('下一页'));
    await t.pumpAndSettle();
    expect(value, 3);
    await t.pumpWidget(stage(.vertical, count: 0));
    expect(label('下一页'), findsNothing);
  });

  testWidgets('自适应页码极窄和大字不会挤出；不把当前页折叠成省略号', (t) async {
    for (final (width, scale) in const [(18.0, 2.0), (86.0, 1.0), (330.0, 1.0), (248.0, 2.5)]) {
      await t.pumpWidget(
        WinStage.build(
          WinPagerControl(pageCount: 123, selectedIndex: 61, onChanged: (_) {}, maxVisible: 6),
          width: width,
          scale: scale,
          fluent: true,
        ),
      );
      expect(label('第 62 页，共 123 页'), findsOne);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('翻页视图惰性建页，快速反向和远距跳页不回调经过的页，缩短数据后可继续翻', (t) async {
    final built = <int>{}, changes = <int>[];
    var count = 100000;
    var page = 0;
    late StateSetter update;
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 160,
          child: StatefulBuilder(
            builder: (context, set) {
              update = set;
              return WinFlipView(
                itemCount: count,
                selectedIndex: page,
                itemBuilder: (context, i) {
                  built.add(i);
                  return Div(
                    key: ValueKey(i),
                    event: .new(behavior: .opaque, onTap: (_) {}),
                  );
                },
                onChanged: (i) => set(() {
                  changes.add(i);
                  page = i;
                }),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(built, {0});
    await t.tap(label('下一页'));
    await t.pump();
    await t.pump(const .new(milliseconds: 50));
    await key(t, .arrowLeft);
    expect(page, 0);
    await key(t, .end);
    expect(find.byKey(const ValueKey(99999)).hitTestable(), findsOne);
    expect(changes, [1, 0, 99999]);
    expect(built.length, lessThan(6));
    update(() {
      count = 3;
      page = 1;
    });
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey(1)).hitTestable(), findsOne);
    await t.tap(label('上一页'));
    await t.pumpAndSettle();
    expect(changes, [1, 0, 99999, 0]);
    expect(t.takeException(), isNull);
  });

  testWidgets('手势吸附只提交一次；外部拒绝改选会回到原页，停用后禁止手势', (t) async {
    final changes = <int>[];
    var value = 0;
    var accept = true;
    Widget stage({bool disabled = false}) => WinStage.build(
      SizedBox(
        height: 160,
        child: StatefulBuilder(
          builder: (context, set) => WinFlipView(
            itemCount: 4,
            selectedIndex: value,
            showButtons: false,
            itemBuilder: (context, i) => Div(
              key: ValueKey(i),
              event: .new(behavior: .opaque, onTap: (_) {}),
            ),
            onChanged: disabled
                ? null
                : (i) => set(() {
                    changes.add(i);
                    if (accept) value = i;
                  }),
          ),
        ),
      ),
      animations: false,
      width: 270,
    );
    Future<void> swipe() async {
      await t.drag(find.byType(WinFlipView), const .new(-180, 0));
      await t.pumpAndSettle();
    }

    await t.pumpWidget(stage());
    await swipe();
    expect(changes, [1]);
    accept = false;
    await swipe();
    expect(changes, [1, 2]);
    expect(find.byKey(const ValueKey(1)).hitTestable(), findsOne);
    await t.pumpWidget(stage(disabled: true));
    await swipe();
    expect(changes, [1, 2]);
    expect(t.takeException(), isNull);
  });
}
