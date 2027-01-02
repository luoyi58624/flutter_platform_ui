import 'package:flutter/widgets.dart' hide Table;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
    testWidgets('经典直角控件 ${ratio}x：小数原点的框线、表头和分隔条都只有一个物理像素', (t) async {
      const size = Size(440, 320);
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = size * ratio;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      final table = TableController(
        rowKey: 'id',
        data: const [],
        headerCellBuilder: WinDetailsHeader.buildCell,
        columns: const [
          .new(key: 'name', prop: 'name', title: '名称', width: 147.5, initialSortAscending: true),
          .new(key: 'size', prop: 'size', title: '大小', width: 117.25),
        ],
      );
      addTearDown(table.dispose);
      await t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const .new(0xffffffff),
              child: Padding(
                padding: const .fromLTRB(13.3, 11.7, 12.4, 0),
                child: Column(
                  spacing: 6.25,
                  crossAxisAlignment: .stretch,
                  children: [
                    const Input(
                      style: .new(border: .all(borderColor: .new(0xff2468ab))),
                    ),
                    const WinStatusBar(parts: [.new(96.25, SizedBox.shrink())]),
                    SizedBox(
                      height: 29.5,
                      child: WinSplitView(
                        pane: const SizedBox.shrink(),
                        extent: 143.3,
                        onChanged: (_) {},
                        child: const SizedBox.shrink(),
                      ),
                    ),
                    const Tabs<int>(
                      value: 0,
                      tabs: [
                        .new(value: 0, label: '首页'),
                        .new(value: 1, label: '第二页'),
                      ],
                    ),
                    WinExpander.panel(
                      title: '进程',
                      expanded: true,
                      onChanged: (_) {},
                      child: const SizedBox(height: 24),
                    ),
                    SizedBox(height: 76, child: Table(controller: table)),
                  ],
                ),
              ),
            ),
          ),
          width: size.width,
        ),
      );
      await t.pumpAndSettle();
      final image = await Pixels.read(t, key);
      // 每次都从实际布局坐标换算，不能先把逻辑坐标、行高分别取整。
      int px(double value) => (value * ratio + 1e-10).round();
      Rect bounds(Type type) => t.getRect(find.byType(type).first);
      void vertical(double x, double y, int ink, {int inside = 0xffffff, bool right = false}) {
        final column = px(x) - (right ? 1 : 0);
        image.check(column, px(y), ink);
        image.check(column - 1, px(y), inside);
        image.check(column + 1, px(y), inside);
      }

      void horizontal(double x, double y, int ink, {int above = 0xffffff, int below = 0xffffff, bool bottom = false}) {
        final row = px(y) - (bottom ? 1 : 0);
        image.check(px(x), row, ink);
        image.check(px(x), row - 1, above);
        image.check(px(x), row + 1, below);
      }

      final input = bounds(Input);
      vertical(input.left, input.center.dy, 0x2468ab);
      vertical(input.right, input.center.dy, 0x2468ab, right: true);
      horizontal(input.center.dx, input.top, 0x2468ab);
      horizontal(input.center.dx, input.bottom, 0x2468ab, bottom: true);
      final status = bounds(WinStatusBar);
      horizontal(status.center.dx, status.top, 0xd7d7d7, below: 0xf0f0f0);
      vertical(status.right - 96.25, status.center.dy, 0xd7d7d7, inside: 0xf0f0f0);
      final split = bounds(WinSplitView);
      vertical(split.left + 143.3, split.center.dy, 0xe1e1e1);
      expect(bounds(WinSplitter).width, 5);
      final tabs = bounds(Tabs<int>);
      horizontal(tabs.left + 12, tabs.top, 0xacacac);
      horizontal(tabs.right - 5, tabs.bottom, 0xacacac, bottom: true);
      image.check(px(tabs.left + 12), px(tabs.bottom) - 1, 0xffffff);
      final group = bounds(WinExpander);
      vertical(group.left, group.bottom - 9, 0x858585);
      vertical(group.right, group.bottom - 9, 0x858585, right: true);
      horizontal(group.center.dx, group.bottom, 0x858585, bottom: true);
      final header = bounds(WinDetailsHeader);
      vertical(header.right, header.top + 6, 0xe6e6e6, right: true);
      horizontal(header.left + 40, header.bottom, 0xe5e5e5, bottom: true);
    });
  }
}
