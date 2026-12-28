import 'package:flutter/rendering.dart';

import '../../../../flutter_widgets.dart';
import '../../component/index.dart';
import '../scrollbar/scrollbar.dart';
import '../physics/physics.dart';
import '../position.dart';
import '../viewport.dart' show VirtualViewport, ScrollAxisPort;

/// 用横纵两个滚动偏移构建唯一视口。
typedef TwoAxisViewportBuilder = Widget Function(
  BuildContext context,
  ScrollHostPosition vertical,
  ScrollHostPosition horizontal,
);

/// 单视口双轴滚动：一个视口同时读取横纵两个滚动位置，不嵌套第二个滚动容器。
///
/// EventEngin 识别拖动并锁定一个轴，两个方向独立保存偏移与惯性。
/// 内容只有 [viewportBuilder] 返回的那一个视口，按两个偏移自行决定挂载与摆放哪些内容，
/// 因此两个方向都可以只处理视口内的部分。
///
/// 滚动位置沿用 Scroll 的实现，嵌套接力、平滑滚轮与平台滚动条的表现一致。
class TwoAxisScroll extends StatelessWidget {
  /// 创建由 [viewportBuilder] 提供视口的双轴滚动。
  const TwoAxisScroll({
    super.key,
    this.horizontalController,
    this.verticalController,
    this.physics,
    this.overscrollBuilder,
    this.scrollbars = true,
    this.scrollbar,
    this.viewportPlacesScrollbars = false,
    this.viewportDecorator,
    required TwoAxisViewportBuilder this.viewportBuilder,
  }) : segments = null,
       contentWidth = null,
       widthListenable = null,
       scrollCacheExtent = null,
       reverseHorizontal = false;

  /// 创建纵向排列 [segments] 的双轴滚动：区段按内容宽度排版，横向位置只平移画面。
  const TwoAxisScroll.virtual({
    super.key,
    this.horizontalController,
    this.verticalController,
    this.physics,
    this.overscrollBuilder,
    this.scrollbars = true,
    this.scrollbar,
    required double Function(double viewportWidth) this.contentWidth,
    this.widthListenable,
    this.reverseHorizontal = false,
    this.scrollCacheExtent,
    this.viewportDecorator,
    required List<Widget> this.segments,
  }) : viewportBuilder = null,
       viewportPlacesScrollbars = false;

  /// 纵向区段的横向零点是否从右边缘开始。编辑器默认仍按物理坐标滚动。
  final bool reverseHorizontal;

  /// 横向滚动位置，缺省由内部持有。
  final ScrollDriver? horizontalController;

  /// 纵向滚动位置，缺省由内部持有。
  final ScrollDriver? verticalController;

  /// 两个方向共用的滚动物理，默认使用 Components.scrollPhysics。
  final ScrollPhysics? physics;

  /// 覆盖硬边界组件。横纵轴各自持有形变进度，不共享动画。
  final OverscrollBuilder? overscrollBuilder;

  /// 是否允许安装滚动条，关闭时不读取组件预设。
  final bool scrollbars;

  /// 两个方向共用的滚动条策略，未指定时使用最近的组件预设。
  final Scrollbar? scrollbar;

  /// 两条滚动条是否交给视口自己摆放。
  ///
  /// 视口里只有一部分区域滚动时（例如表格钉住表头与合计行，只有数据区滚动）设为 true，
  /// 并在视口内把两个方向的 [TwoAxisScrollbar] 各自排在那块区域上，滚动条的轨道就只覆盖它。
  /// 为 false 时滚动条覆盖整个视口。
  final bool viewportPlacesScrollbars;

  /// 用两个偏移构建视口；视口负责向两个偏移上报视口尺寸与内容范围。
  final TwoAxisViewportBuilder? viewportBuilder;

  /// 在两个滚动偏移共用的视口外包装固定布局，含义同 Scroll.viewportDecorator。
  ///
  /// 包装处位于区段横向平移之外，固定装饰不会随正文滚动。
  final Widget Function(BuildContext context, Widget viewport)? viewportDecorator;

  /// 纵向滚动的区段。
  final List<Widget>? segments;

  /// 布局期按视口宽度给出内容宽度；结果小于视口时按视口宽度铺满。
  final double Function(double viewportWidth)? contentWidth;

  /// [contentWidth] 依赖的值变化时通知重新求宽，例如编辑器在行布局后更新最长行宽。
  final Listenable? widthListenable;

  /// 区段视口的预布局范围，含义同 Scroll.scrollCacheExtent。
  final ScrollCacheExtent? scrollCacheExtent;

  @override
  Widget build(BuildContext context) {
    final components = ComponentProvider.of(context);
    final bar = scrollbars ? scrollbar ?? components.scrollbarBuilder?.call(context) : null;
    final behavior = ScrollConfiguration.of(context);
    return ScrollHost(
      driver: verticalController,
      secondary: horizontalController,
      direction: .down,
      crossDirection: reverseHorizontal ? .left : .right,
      behavior: behavior,
      physics: physics ?? components.scrollPhysics(behavior.getPlatform(context)),
      builder: (context, vertical, cross, devices, key) {
        final horizontal = cross!;
        final builder = viewportBuilder;
        final viewport =
            builder?.call(context, vertical, horizontal) ??
            VirtualViewport(
              axisDirection: .down,
              offset: vertical,
              horizontal: horizontal,
              dragDevices: devices,
              segments: segments!,
              contentWidth: contentWidth,
              widthListenable: widthListenable,
              scrollCacheExtent: scrollCacheExtent,
            );
        Widget content = viewportDecorator?.call(context, viewport) ?? viewport;
        if (builder != null) {
          content = ScrollAxisPort(position: vertical, dragDevices: devices, child: content);
        }
        content = ScrollAxisPort(position: horizontal, dragDevices: devices, child: content);
        final effect = overscrollBuilder ?? components.overscrollBuilder;
        content = horizontal.decorateOverscroll(effect, KeyedSubtree(key: key, child: content));
        content = vertical.decorateOverscroll(effect, content);
        if (viewportPlacesScrollbars) return _AxisBars(bar: bar, child: content);
        if (bar == null) return content;
        content = bar.build(context, content, vertical.driver, .down);
        return bar.build(context, content, horizontal.driver, horizontal.axisDirection);
      },
    );
  }
}

class _AxisBars extends InheritedWidget {
  const _AxisBars({required this.bar, required super.child});
  final Scrollbar? bar;

  @override
  bool updateShouldNotify(_AxisBars oldWidget) => bar != oldWidget.bar;
}

/// 在固定表头、行尾以外的区域摆放某一轴的滚动条。
class TwoAxisScrollbar extends StatelessWidget {
  const TwoAxisScrollbar({super.key, required this.axis});

  /// 滚动条负责的轴。默认不从手势方向推断。
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final bar = context.dependOnInheritedWidgetOfExactType<_AxisBars>()?.bar;
    if (bar == null || bar is NoScrollbar) return const SizedBox.shrink();
    final position = ScrollScope.maybeOf(context, axis: axis)!;
    return _ScrollbarBox(child: bar.build(context, const SizedBox.expand(), position.driver, position.axisDirection));
  }
}

class _ScrollbarBox extends SingleChildRenderObjectWidget {
  const _ScrollbarBox({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrollbarBox();
}

class _RenderScrollbarBox extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    bool overTrack = false;
    bool overHoverRegion = false;
    void visit(RenderObject node) {
      if (overTrack || overHoverRegion) return;
      if (node is RenderCustomPaint) {
        final painter = node.foregroundPainter;
        if (painter is ScrollbarPainter) {
          final local = node.globalToLocal(position, ancestor: this);
          overTrack = painter.hitTest(local) ?? false;
          overHoverRegion = painter.hitTestInteractive(local, .mouse, forHover: true);
          return;
        }
      }
      node.visitChildren(visit);
    }

    visitChildren(visit);
    if (overTrack) return super.hitTest(result, position: position);
    // 隐藏的滑块也要收到悬停事件，同时放行正文的点击。
    if (overHoverRegion) super.hitTest(result, position: position);
    return false;
  }
}
