import 'package:core_widgets/base_widgets.dart' as base;
import 'package:core_widgets/cores.dart' as core;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// 固定鼠标，连续输入离散滚轮。两种视口共用行高、底色和时钟，不混入磁盘、图标或图片解码。
class WheelCase {
  WheelCase(this.scene, this.viewId);

  static const count = 1000;
  static const step = Duration(milliseconds: 16);
  static const point = Offset(120, 254);
  static const hover = Style(bgColor: .new(0xffe5f3ff));
  static const pulses = 32, spacing = 4;
  // 第 0 帧建立时钟，最后一格后再走 13 帧，覆盖最长 200 ms 的动画。
  static const frames = (pulses - 1) * spacing + 1 + 13;
  static const target = 14100.0;

  final String scene;
  final int viewId;
  late core.ScrollState scroll;
  late final _table = base.TableController(
    rowKey: 'name',
    columns: const [
      .new(title: '名称', prop: 'name', width: 200),
      .new(title: '修改日期', prop: 'modified', width: 180),
      .new(title: '类型', prop: 'type', width: 120),
      .new(title: '大小', prop: 'size', width: 100, align: .right),
    ],
    data: [
      for (var i = 0; i < count; i++)
        {'name': '条目 $i.txt', 'modified': '2026/12/28 20:52', 'type': '文本文档', 'size': '$i KB'},
    ],
  );

  /// 在滚轮发出之前连接鼠标。只有 PointerScrollEvent 不会让 MouseTracker 跟踪设备。
  PointerAddedEvent get add => .new(viewId: viewId, kind: .mouse, position: point);
  PointerRemovedEvent get remove => .new(viewId: viewId, kind: .mouse, position: point);

  /// 每 64 ms 续接一格，真实经过输入分派、加速、平滑插值和帧尾重新命中。
  PointerScrollEvent wheel(int frame) =>
      .new(viewId: viewId, kind: .mouse, timeStamp: step * frame, position: point, scrollDelta: const .new(0, 120));

  /// 常驻文本行区分纯滚动成本；四列虚拟表格还要挂载新行。
  Widget tree() => Directionality(
    textDirection: .ltr,
    child: Align(
      alignment: .topLeft,
      child: SizedBox(
        width: 640,
        height: 512,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) {
            // 初次布局在预热前完成，只认基准正文，不把行内视口或 SDK 的位置带入采样。
            if (n.depth != 0 || n.metrics.axis != .vertical || !n.context.mounted) return false;
            final state = core.Scroll.maybeOf(n.context);
            if (state != null &&
                state.mounted &&
                state.axis == .vertical &&
                n.context.findAncestorStateOfType<ScrollableState>() == null) {
              scroll = state;
            }
            return false;
          },
          child: switch (scene) {
            'list' => core.Scroll(
              scrollbar: const core.NoScrollbar(),
              children: [
                for (var i = 0; i < count; i++)
                  core.Div(
                    style: const .new(height: 24, onHover: hover),
                    child: '条目 $i.txt',
                  ),
              ],
            ),
            'table' => base.Table(
              controller: _table,
              style: const .new(
                height: 512,
                rowHeight: 24,
                headerHeight: 32,
                gridLines: false,
                row: .new(onHover: hover),
                cell: .new(fontSize: 13, maxLines: 1),
              ),
            ),
            _ => throw ArgumentError.value(scene),
          },
        ),
      ),
    ),
  );

  void dispose() {
    if (scene == 'table') _table.dispose();
  }
}
