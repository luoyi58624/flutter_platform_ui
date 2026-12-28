import 'package:flutter/gestures.dart' show DragStartBehavior;

import '../../flutter_widgets.dart';
import '../cores/component/index.dart' show ComponentProvider;
import '../cores/scroll/physics/physics.dart';
import '../cores/scroll/position.dart';
import '../cores/scroll/virtual/list.dart';
import '../cores/scroll/virtual/internal/render.dart' show RenderVirtualItems;
import '../cores/scroll/virtual/internal/child_source.dart' show VirtualItemParentData;
import '../cores/scroll/viewport.dart';

/// 分页控制器。页码从 0 开始，拖动过程中 [page] 包含页内进度。
class PageDriver extends ScrollDriver {
  /// 默认从第 0 页开始。keepPage 为 true 时，通过 PageStorageKey 记住页码。
  PageDriver({this.initialPage = 0, this.viewportFraction = 1, bool keepPage = true, super.onAttach, super.onDetach})
    : assert(initialPage >= 0),
      assert(viewportFraction > 0 && viewportFraction.isFinite),
      super(keepOffset: keepPage);

  /// 首次挂载显示的页码。
  final int initialPage;

  /// 每一页沿主轴占视口的比例。
  final double viewportFraction;

  double get _stride => position.viewportDimension * viewportFraction;

  /// 当前位置折算成从零开始的页码，包括滑动中的小数部分。未挂载或主轴长度为零时返回 null。
  double? get page => !attached || _stride == 0 ? null : offset / _stride;

  /// 立即定位到指定页。
  void jumpToPage(int page) {
    if (attached) jumpTo(page * _stride);
  }

  /// 动画定位到指定页；用户按下或发出新命令时可中断。
  Future<void> animateToPage(int page, {required Duration duration, Curve curve = Curves.easeOut}) =>
      attached ? animateTo(page * _stride, duration: duration, curve: curve) : .value();

  /// 从最接近的整页向后翻一页。时长由 duration 指定，默认先快后慢。
  Future<void> nextPage({required Duration duration, Curve curve = Curves.easeOut}) =>
      animateToPage((page ?? 0).round() + 1, duration: duration, curve: curve);

  /// 从最接近的整页向前翻一页，到达首页后不会继续向前。
  Future<void> previousPage({required Duration duration, Curve curve = Curves.easeOut}) =>
      animateToPage((page ?? 0).round() - 1, duration: duration, curve: curve);
}

/// 分页视口。每页是一个定长虚拟条目，和普通列表共用按下、拖动、接力、取消及吸附。
class PageView extends StatefulWidget {
  /// 判断目标是否处在当前页，防止后台表单的定位请求把视口切回旧页。
  static bool isCurrent(RenderObject target) {
    var child = target;
    for (var parent = child.parent; parent != null; parent = parent.parent) {
      if (parent is RenderVirtualItems && parent.hasSize && parent.constraints.position.driver is PageDriver) {
        final driver = parent.constraints.position.driver as PageDriver;
        if (driver.page?.round() != (child.parentData! as VirtualItemParentData).slot?.index) return false;
      }
      child = parent;
    }
    return true;
  }

  /// 使用现有组件作为页面。页面较多时建议使用 [PageView.builder]。
  const PageView({
    super.key,
    this.scrollDirection = .horizontal,
    this.reverse = false,
    this.controller,
    this.physics,
    this.overscrollBuilder,
    this.pageSnapping = true,
    this.onPageChanged,
    this.children = const [],
    this.dragStartBehavior = .start,
    this.allowImplicitScrolling = false,
    this.restorationId,
    this.clipBehavior = .hardEdge,
    this.scrollBehavior,
    this.padEnds = true,
    this.hitTestBehavior = .opaque,
  }) : itemBuilder = null,
       itemCount = null,
       findChildIndexCallback = null;

  /// 通过索引按需创建页面。
  const PageView.builder({
    super.key,
    this.scrollDirection = .horizontal,
    this.reverse = false,
    this.controller,
    this.physics,
    this.overscrollBuilder,
    this.pageSnapping = true,
    this.onPageChanged,
    required IndexedWidgetBuilder this.itemBuilder,
    this.findChildIndexCallback,
    required int this.itemCount,
    this.dragStartBehavior = .start,
    this.allowImplicitScrolling = false,
    this.restorationId,
    this.clipBehavior = .hardEdge,
    this.scrollBehavior,
    this.padEnds = true,
    this.hitTestBehavior = .opaque,
  }) : children = const [],
       assert(itemCount >= 0);

  /// 按顺序展示的页面；builder 构造时为空。
  final List<Widget> children;

  /// 按需构建索引对应的页面，索引从零开始。
  final IndexedWidgetBuilder? itemBuilder;

  /// 页面重排后通过 Key 返回新索引；删除的页面返回 null。
  final ChildIndexGetter? findChildIndexCallback;

  /// builder 的页面总数。直接传入 children 时由其长度决定。
  final int? itemCount;

  /// 翻页主轴，默认水平。
  final Axis scrollDirection;

  /// 反转当前阅读方向下的翻页顺序。
  final bool reverse;

  /// 松手后吸附到整页；关闭则可停在两页之间。
  final bool pageSnapping;

  /// 允许后代请求将自己移入视口，并在首尾各预留一屏缓存。
  final bool allowImplicitScrolling;

  /// 单页窄于视口时，给首尾留出使页面可居中的空白。
  final bool padEnds;

  /// 用于定位页码和读取进度。未传入时由视口自行维护。
  final PageDriver? controller;

  /// 拖动和回弹算法，默认取 Components.scrollPhysics。整页吸附由 pageSnapping 单独控制。
  final ScrollPhysics? physics;

  /// 首尾两页的硬边界效果，默认由 Components.overscrollBuilder 提供。
  final OverscrollBuilder? overscrollBuilder;

  /// 最接近当前位置的页码变化时调用，参数从零开始。
  final ValueChanged<int>? onPageChanged;

  /// 从按下处还是从识别成功处计算初始位移，默认后者。
  final DragStartBehavior dragStartBehavior;

  /// 在当前恢复作用域内标识这组页面。为空时不登记恢复数据。
  final String? restorationId;

  /// 超出视口部分的裁剪方式。
  final Clip clipBehavior;

  /// 提供允许拖动的设备、切换滚轮方向的修饰键和目标平台。
  final ScrollBehavior? scrollBehavior;

  /// 空白区域的命中行为。默认不透明。
  final HitTestBehavior hitTestBehavior;

  /// 允许隐式滚动时，前后各缓存一屏；否则只构建可见页。
  ScrollCacheExtent get scrollCacheExtent => .viewport(allowImplicitScrolling ? 1 : 0);

  @override
  State<PageView> createState() => _PageState();
}

class _PageState extends State<PageView> {
  final _own = PageDriver();
  PageDriver get _driver => widget.controller ?? _own;
  ScrollHostPosition? _position;
  late int _lastPage = _driver.initialPage;
  double _extent = 0;

  void _report() {
    if (_extent <= 0) return;
    final page = (_position!.pixels / _extent).round().clamp(0, (_count - 1).clamp(0, _count));
    if (page == _lastPage) return;
    _lastPage = page;
    widget.onPageChanged?.call(page);
  }

  int get _count => widget.itemCount ?? widget.children.length;

  double _snap(double pixels, double speed) {
    if (_extent == 0) return 0;
    final page = pixels / _extent;
    return (page + (speed.abs() < 50 ? 0 : speed.sign * .5)).round() * _extent;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final vertical = widget.scrollDirection == .vertical;
      final viewport = vertical ? box.maxHeight : box.maxWidth;
      if (viewport <= 0) return const SizedBox.shrink();
      final extent = _extent = viewport * _driver.viewportFraction;
      final direction = getAxisDirectionFromAxisReverseAndDirectionality(
        context,
        widget.scrollDirection,
        widget.reverse,
      );
      final behavior = widget.scrollBehavior ?? ScrollConfiguration.of(context);
      final components = ComponentProvider.of(context);
      return ScrollHost(
        driver: _driver,
        direction: direction,
        physics: widget.physics ?? components.scrollPhysics(behavior.getPlatform(context)),
        behavior: behavior,
        dragStart: widget.dragStartBehavior,
        restorationId: widget.restorationId,
        hitTest: widget.hitTestBehavior,
        page: (initial: _driver.initialPage, extent: extent),
        semanticChildCount: _count,
        builder: (context, position, _, devices, key) {
          if (_position != position) {
            _position?.removeListener(_report);
            _position = position..addListener(_report);
            _lastPage = (position.pixels / extent).round();
          }
          position
            ..snap = widget.pageSnapping ? _snap : null
            ..allowImplicitScrolling = widget.allowImplicitScrolling;
          final pad = widget.padEnds ? (viewport - extent) / 2 : 0.0;
          final items = VirtualList.builder(
            itemCount: _count,
            itemExtent: extent,
            findChildIndexCallback: widget.findChildIndexCallback,
            itemBuilder: widget.itemBuilder ?? (_, i) => widget.children[i],
          );
          return position.decorateOverscroll(
            widget.overscrollBuilder ?? components.overscrollBuilder,
            VirtualViewport(
              key: key,
              axisDirection: direction,
              dragDevices: devices,
              offset: position,
              clipBehavior: widget.clipBehavior,
              hitTestBehavior: widget.hitTestBehavior,
              scrollCacheExtent: widget.scrollCacheExtent,
              segments: [
                pad <= 0
                    ? items
                    : VirtualPadding(
                        padding: vertical ? .symmetric(vertical: pad) : .symmetric(horizontal: pad),
                        child: items,
                      ),
              ],
            ),
          );
        },
      );
    },
  );

  @override
  void dispose() {
    _position?.removeListener(_report);
    _own.dispose();
    super.dispose();
  }
}
