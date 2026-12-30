import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  Finder row(int value) => find.byKey(ValueKey<int>(value));
  final options = <SelectOption<int>>[for (var i = 0; i < 10; i++) .new(value: i, label: '项目$i', disabled: i == 2)];
  Future<void> key(WidgetTester t, LogicalKeyboardKey key, {bool control = false, bool shift = false}) async {
    if (control) await t.sendKeyDownEvent(.controlLeft);
    if (shift) await t.sendKeyDownEvent(.shiftLeft);
    await t.sendKeyEvent(key);
    if (shift) await t.sendKeyUpEvent(.shiftLeft);
    if (control) await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
  }

  testWidgets('扩展选择：锚点不随 Shift 伸缩，Ctrl 切换和全选跳过禁用行', (t) async {
    var values = <int>{};
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 150,
          child: StatefulBuilder(
            builder: (context, update) => WinListBox<int>(
              options: options,
              selected: values,
              mode: .extended,
              onChanged: (v) => update(() => values = v),
            ),
          ),
        ),
      ),
    );
    await t.tap(row(1));
    await t.pumpAndSettle();
    expect(values, {1});
    await key(t, .arrowDown, shift: true);
    expect(values, {1, 3});
    await key(t, .arrowDown, shift: true);
    expect(values, {1, 3, 4});
    await key(t, .arrowUp, shift: true);
    expect(values, {1, 3});
    await key(t, .arrowDown, control: true);
    expect(values, {1, 3});
    await key(t, .space, control: true);
    expect(values, {1, 3, 4});
    await t.sendKeyDownEvent(.controlLeft);
    await t.tap(row(1));
    await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
    expect(values, {3, 4});
    await key(t, .keyA, control: true);
    expect(values, {0, 1, 3, 4, 5, 6, 7, 8, 9});
    await t.tap(row(2));
    await t.pumpAndSettle();
    expect(values, hasLength(9));
  });

  testWidgets('复选列表只在点击或空格切换，回车激活当前项，重排后跟随业务值', (t) async {
    var values = <int>{0, 2};
    final calls = <int>[];
    var reversed = false;
    late StateSetter update;
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 190,
          child: StatefulBuilder(
            builder: (context, set) {
              update = set;
              return WinListBox<int>(
                options: reversed ? options.reversed.toList() : options,
                selected: values,
                mode: .checked,
                autofocus: true,
                onChanged: (v) => set(() => values = v),
                onActivate: calls.add,
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await key(t, .arrowDown);
    expect(values, {0, 2});
    await key(t, .space);
    expect(values, {0, 1, 2});
    expect(t.widget<Div>(row(1)).semantics!.properties.checked, isTrue);
    expect(t.widget<Div>(row(2)).semantics!.properties.onTap, isNull);
    update(() => reversed = true);
    await t.pumpAndSettle();
    await key(t, .enter);
    expect(calls, [1]);
    expect(row(1).hitTestable(), findsOne);
    final check = find.descendant(of: row(1), matching: find.byType(WinCheckbox));
    await t.tapAt(t.getCenter(check));
    await t.pumpAndSettle();
    expect(values, {0, 2});
    await key(t, .keyA, control: true);
    expect(values, hasLength(10));
  });

  for (final grid in [false, true]) {
    testWidgets('同窗移动光标不重查虚拟行，只刷新新旧焦点项 grid=$grid', (t) async {
      final reads = <int>[];
      final builds = <int>[];
      var lookups = 0;
      final source = WinListSource<int>(
        itemCount: 1000000,
        itemAt: (index) {
          reads.add(index);
          return .new(value: index);
        },
        indexOfValue: (value) {
          lookups++;
          return value;
        },
      );
      void changed(Set<int> _) => fail('移动光标不应提交选区');

      await t.pumpWidget(
        WinStage.build(
          SizedBox(
            height: 196,
            child: grid
                ? WinGridView<int>(
                    options: source,
                    selected: const {0},
                    mode: .extended,
                    autofocus: true,
                    onChanged: changed,
                    itemHeight: 48,
                    itemBuilder: (_, item) {
                      builds.add(item.value);
                      return const SizedBox.shrink();
                    },
                  )
                : WinListBox<int>(
                    options: source,
                    selected: const {0},
                    mode: .checked,
                    autofocus: true,
                    onChanged: changed,
                  ),
          ),
          width: 360,
        ),
      );
      await t.pumpAndSettle();
      expect(row(2), findsOneWidget);
      reads.clear();
      builds.clear();
      lookups = 0;
      await key(t, grid ? .arrowRight : .arrowDown, control: grid);
      expect(lookups, 0);
      expect(reads, everyElement(1));
      expect(reads.length, lessThanOrEqualTo(3));
      if (grid) expect(builds, unorderedEquals([0, 1]));
      expect(t.widget<Div>(row(0)).style!.outline, isNull);
      expect(t.widget<Div>(row(1)).style!.outline, isNotNull);
      expect(t.widget<Div>(row(0)).selected, isTrue);
    });
  }

  testWidgets('一万行列表按视口构建，End、PageUp 和 Home 不挂载中间行，相邻选择无空隙', (t) async {
    var builds = 0;
    final items = <SelectOption<int>>[
      for (var i = 0; i < 10000; i++)
        .new(
          value: i,
          label: Builder(
            builder: (context) {
              builds++;
              return const WinIcon(.document);
            },
          ),
        ),
    ];
    var selected = <int>{0};
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 120,
          child: StatefulBuilder(
            builder: (context, set) => WinListBox<int>(
              options: items,
              selected: selected,
              autofocus: true,
              onChanged: (next) => set(() => selected = next),
            ),
          ),
        ),
        scale: 1.75,
      ),
    );
    await t.pumpAndSettle();
    expect(t.getRect(row(0)).bottom, t.getRect(row(1)).top);
    await key(t, .end);
    expect(selected, {9999});
    expect(row(9999).hitTestable(), findsOne);
    expect(row(0), findsNothing);
    await key(t, .pageUp);
    expect(selected.single, lessThan(9999));
    expect(row(selected.single).hitTestable(), findsOne);
    await key(t, .home);
    expect(row(0).hitTestable(), findsOne);
    expect(builds, lessThan(150));
  });

  testWidgets('多选行从文字到右边界连续填充，分数 DPI 相邻两行不夹白线', (t) async {
    addTearDown(t.view.resetDevicePixelRatio);
    for (final dpi in [1.0, 1.25, 1.5, 1.75, 2.0]) {
      t.view.devicePixelRatio = dpi;
      final boundary = GlobalKey();
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: boundary,
            child: SizedBox(
              height: 106,
              child: WinListBox<int>(
                options: options,
                mode: .extended,
                rowHeight: 23,
                selected: const {0, 1},
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final origin = t.getTopLeft(find.byKey(boundary));
      final first = t.getRect(row(0)).shift(-origin);
      final image = await Pixels.read(t, boundary);
      final join = (first.bottom * dpi).round();
      final x = (first.right * dpi).floor() - 6;
      final fill = image.rgba.getUint32(4 * ((join - 6) * image.width + x)) >> 8;
      expect(fill, isNot(0xffffff));
      for (var y = join - 3; y <= join + 3; y++) {
        image.check(x, y, fill);
        image.check((first.center.dx * dpi).round(), y, fill);
      }
    }
  });

  testWidgets('普通列表项和相邻网格一样：分数缩放下选中边框各占一个像素，没有混色或空行', (t) async {
    addTearDown(t.view.reset);
    final boundary = GlobalKey();
    for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(600, 450) * ratio;
      await t.pumpWidget(
        // 用根视图的物理网格取样。把居中的子树单独导出，会在分数原点上再取整一次。
        RepaintBoundary(
          key: boundary,
          child: WinStage.build(
            Padding(
              padding: const .only(top: 1.17),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  for (var i = 0; i < 2; i++)
                    SizedBox(
                      height: 38,
                      child: WinListItem(key: ValueKey(i), title: '项目$i', selected: true, onTap: (_) {}),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final first = t.getRect(row(0));
      expect(t.getTopLeft(row(1)).dy, closeTo(first.bottom, .001));
      final join = (first.bottom * ratio + 1e-10).round();
      final x = (first.right * ratio).floor() - 8;
      final snapshot = await Pixels.read(
        t,
        boundary,
        region: .fromLTWH(x / ratio, (join - 3) / ratio, 1 / ratio, 6 / ratio),
      );
      for (var dy = -3; dy <= 2; dy++) {
        snapshot.check(0, 3 + dy, dy == -1 || dy == 0 ? 0x99d1ff : 0xcce8ff);
      }
    }
  });

  testWidgets('百万条只读数据源：初选、键入、外部跳转和回到零都只读取视口内和目标附近的条目', (t) async {
    var reads = 0;
    var selected = <int>{900000};
    late StateSetter update;
    final queries = <(String, int)>[];
    final source = WinListSource<int>(
      itemCount: 1000000,
      itemAt: (i) {
        if (++reads > 450) fail('不应遍历未显示的数据');
        return .new(value: i, label: i == 800000 ? 'Beta' : '项目$i');
      },
      indexOfValue: (i) => i,
      findPrefix: (prefix, start) {
        queries.add((prefix, start));
        return prefix == 'b' ? 800000 : null;
      },
    );
    expect(() => source[-1], throwsRangeError);
    expect(() => source.clear(), throwsUnsupportedError);
    expect(() => source[1] = const .new(value: 2), throwsUnsupportedError);
    expect(reads, 0);
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 160,
          child: StatefulBuilder(
            builder: (_, set) {
              update = set;
              return WinListBox<int>(
                options: source,
                autofocus: true,
                selected: selected,
                onChanged: (v) => set(() => selected = v),
              );
            },
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(row(900000).hitTestable(), findsOne);
    await t.sendKeyEvent(.keyB, character: 'B');
    await t.pumpAndSettle();
    expect(queries, [('b', 900001)]);
    expect(selected, {800000});
    update(() => selected = {999998});
    await t.pumpAndSettle();
    expect(row(999998).hitTestable(), findsOne);
    await key(t, .arrowDown);
    expect(selected, {999999});
    update(() => selected = {0});
    await t.pumpAndSettle();
    expect(row(0).hitTestable(), findsOne);
    expect(reads, lessThan(450));
  });

  testWidgets('单选框快速按字母定位；只读、空选项不提交也不占用焦点', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final selections = <int>[];
    Widget frame({bool enabled = true, bool empty = false}) => WinStage.build(
      SizedBox(
        height: 150,
        child: WinListBox<int>(
          options: empty
              ? const []
              : const [.new(value: 1, label: 'Alan'), .new(value: 2, label: 'Bob'), .new(value: 3, label: 'Bea')],
          selected: const {1},
          autofocus: true,
          focusNode: focus,
          onChanged: enabled ? (v) => selections.add(v.single) : null,
        ),
      ),
    );
    await t.pumpWidget(frame());
    await t.pumpAndSettle();
    await t.sendKeyEvent(.keyB, character: 'b');
    await t.pump();
    await t.sendKeyEvent(.keyE, character: 'e');
    await t.pumpAndSettle();
    expect(selections, [2, 3]);
    await t.pumpWidget(frame(enabled: false));
    await t.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    await t.tap(row(2));
    await t.pumpWidget(frame(empty: true));
    await t.pumpAndSettle();
    expect(focus.canRequestFocus, isFalse);
    expect(selections, [2, 3]);
  });
}
