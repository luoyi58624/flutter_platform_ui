import 'package:flutter/gestures.dart' show DragStartBehavior;

import '../../flutter_widgets.dart';
import '../cores/scroll/scroll.dart' show Scroll, ScrollState, ScrollLayout;
import '../cores/scroll/scrollbar/scrollbar.dart' show NoScrollbar;
import '../cores/scroll/physics/physics.dart';
import '../cores/scroll/viewports/virtual/list.dart';
import '../cores/scroll/viewports/virtual/internal/render.dart' show RenderVirtualItems;
import '../cores/scroll/viewports/virtual/internal/child_source.dart' show VirtualItemParentData;

/// 分页命令和页码监听。各 [PageView] 的像素、动画与手势始终由本层 [ScrollState] 管理。
class PageDriver extends ChangeNotifier {
  /// 默认从第 0 页开始。keepPage 为 true 时，通过 PageStorageKey 记住页码。
  PageDriver({this.initialPage = 0, this.viewportFraction = 1, this.keepPage = true})
    : assert(initialPage >= 0),
      assert(viewportFraction > 0 && viewportFraction.isFinite);

  /// 首次挂载显示的页码。
  final int initialPage;

  /// 每一页沿主轴占视口的比例。
  final double viewportFraction;

  /// 是否在同一路由内保留页码，不影响系统状态恢复。
  final bool keepPage;

  final _views = <_PageState>{};

  /// 是否至少有一个正在显示的分页视口。
  bool get attached => _views.isNotEmpty;

  /// 任一分页正在拖动、吸附或执行翻页动画时为 true。不包含页内列表的运动。
  bool get isScrolling => _views.any((view) => view._scroll!.isScrolling.value);

  /// 最近挂载的视口当前页码，包括滑动中的小数部分。未挂载或主轴长度为零时返回 null。
  /// 新视口完成首次布局时也会通知监听者，此时可读取恢复后的页码。
  double? get page => attached ? _views.last._page : null;

  void _changed() => notifyListeners();

  int _command = 0;

  /// 交付期间通知可同步发起另一条命令。新命令接管所有窗口，旧循环不能再写下一个。
  Iterable<_PageState> _targets() sync* {
    final command = ++_command;
    for (final view in _views.toList()) {
      if (command != _command) return;
      yield view;
    }
  }

  /// 立即定位到指定页。共享控制器时，各视口分别限制到有效页码，再按实际页宽换算。
  void jumpToPage(int page) {
    for (final view in _targets()) {
      view._scroll?.jumpTo(view._index(page) * view._extent);
    }
  }

  /// 动画定位到指定页；用户按下或发出新命令时可中断。
  Future<void> animateToPage(int page, {required Duration duration, Curve curve = Curves.easeOut}) async {
    await Future.wait([for (final view in _targets()) view._animateToPage(page, duration, curve)]);
  }

  int get _currentIndex => attached ? _views.last._currentIndex ?? 0 : 0;

  /// 从最接近的整页向后翻一页。时长由 duration 指定，默认先快后慢。
  Future<void> nextPage({required Duration duration, Curve curve = Curves.easeOut}) =>
      animateToPage(_currentIndex + 1, duration: duration, curve: curve);

  /// 从最接近的整页向前翻一页，到达首页后不会继续向前。
  Future<void> previousPage({required Duration duration, Curve curve = Curves.easeOut}) =>
      animateToPage(_currentIndex - 1, duration: duration, curve: curve);
}

/// 分页视口。每页是一个定长虚拟条目，和普通列表共用按下、拖动、接力、取消及吸附。
class PageView extends StatefulWidget {
  /// 判断目标是否处在当前页，防止后台表单的定位请求把视口切回旧页。
  static bool isCurrent(RenderObject target) {
    var child = target;
    for (var parent = child.parent; parent != null; parent = parent.parent) {
      if (parent is RenderVirtualItems && parent.hasSize) {
        // 页内列表也可能是虚拟段。只检查分页自己的宿主，不使用共享控制器最后挂载的兄弟视口。
        final scroll = parent.constraints.state;
        final owner = scroll.context.findAncestorStateOfType<_PageState>();
        if (owner != null && owner._scroll == scroll) {
          final index = (child.parentData! as VirtualItemParentData).slot?.index;
          if (owner._currentIndex != index) return false;
        }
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
  final Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  overscrollBuilder;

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

class _PageState extends State<PageView> with RestorationMixin {
  final _savedPage = RestorableDouble(0);
  PageDriver? _attachedDriver;
  ScrollState? _scroll;
  int _lastPage = 0;
  double _extent = 0;
  bool _collapsed = false;
  ({double from, int to, Tween<double> pixels})? _animation;
  double? get _page => _scroll?.hasDimensions == true ? _scroll!.offset / _extent : null;

  /// 起点和终点按页保存。每个视口只更新自己这次请求的像素区间，时钟和打断仍由本层滚动管理。
  Future<void> _animateToPage(int page, Duration duration, Curve curve) async {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasDimensions) return;
    // 无首尾留白时多个页码可能被夹到同一个像素。裁剪只用于当前运动，不能覆盖原指令。
    final target = _index(page);
    final pixels = Tween<double>();
    _animation = (from: scroll.offset / _extent, to: target, pixels: pixels);
    try {
      await scroll.animatePage(target * _extent, duration: duration, curve: curve, trajectory: pixels);
    } finally {
      // 新请求可在旧 Future 完成前接管，旧请求不能清掉新请求的端点。
      if (identical(_animation?.pixels, pixels)) _animation = null;
    }
  }

  @override
  String? get restorationId => widget.restorationId;

  /// 旧版已将分数页码存入 pixels。沿用原键，优先恢复系统状态，其次读取路由内的页码。
  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    final restored = bucket?.contains('pixels') ?? false;
    registerForRestoration(_savedPage, 'pixels');
    if (!restored) {
      final driver = widget.controller;
      final saved = driver?.keepPage == false ? null : PageStorage.maybeOf(context)?.readState(context);
      _savedPage.value = saved is double ? saved : _index(driver?.initialPage ?? 0).toDouble();
    }
    if (_scroll case final scroll?) scroll.correctLayout(_savedPage.value * _extent - scroll.offset);
    _lastPage = _index(_savedPage.value.round());
  }

  /// 只在本层停稳时记录页码。底层 Scroll 不再用像素覆盖同一个 PageStorageKey。
  void _activityChanged() {
    final page = _page;
    if (page == null) return;
    _remember(page);
    _attachedDriver?._changed();
  }

  /// 瞬时跳页不会切换活动状态。它和动画停稳都要在本次回调内保存分数页码。
  void _remember(double page) {
    if (_scroll!.isScrolling.value) return;
    if (widget.controller?.keepPage != false) PageStorage.maybeOf(context)?.writeState(context, page);
    if (!restorePending) _savedPage.value = page;
  }

  /// 只接入本层滚动宿主，不替换视口，也不改变内层列表的手势或吸附规则。
  Widget _bind(BuildContext context, Widget viewport) {
    final scroll = Scroll.of(context);
    final driver = _collapsed ? null : widget.controller;
    if (_scroll != scroll || _attachedDriver != driver) {
      _detach();
      _scroll = scroll;
      _lastPage = _index((scroll.offset / _extent).round());
      scroll.offsetListenable.addListener(_report);
      scroll.isScrolling.addListener(_activityChanged);
      _attachedDriver = driver;
      if (driver != null) {
        driver._views.add(this);
        // 标题栏等观察者可能先于正文挂载。等本帧行程就绪，不在 build 中通知。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _attachedDriver == driver && driver._views.last == this) driver._changed();
        });
      }
    }
    scroll
      ..snap = widget.pageSnapping ? _snap : null
      ..allowImplicitScrolling = widget.allowImplicitScrolling;
    return viewport;
  }

  void _detach() {
    _scroll?.offsetListenable.removeListener(_report);
    _scroll?.isScrolling.removeListener(_activityChanged);
    _attachedDriver?._views.remove(this);
    _attachedDriver = null;
    _scroll = null;
  }

  @override
  void deactivate() {
    // 后代卸载时可能中止手势，此时不能再查找祖先的 PageStorage。
    _scroll?.isScrolling.removeListener(_activityChanged);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _scroll?.isScrolling.addListener(_activityChanged);
  }

  void _report() {
    final current = _page;
    if (current == null) return;
    _remember(current);
    _attachedDriver?._changed();
    if (_page != current) return; // 监听器已同步移到另一页，不能覆盖它刚报告的页码。
    final page = _index(current.round());
    if (page == _lastPage) return;
    _lastPage = page;
    if (_count > 0) widget.onPageChanged?.call(page);
  }

  int get _count => widget.itemCount ?? widget.children.length;
  // 超宽末页仍可继续向后平移。保留连续进度，但离散页号永远不能越过最后一页。
  int? get _currentIndex {
    final current = _page;
    return current == null || _count == 0 ? null : _index(current.round());
  }

  int _index(int page) => page.clamp(0, _count > 0 ? _count - 1 : 0);

  /// 松手时只选一次目标页。弹簧沿用当时的坐标系，换宽后按本视口的实际页长投影。
  ({double target, double Function() scale}) _snap(double pixels, double speed) {
    final extent = _extent;
    // 只有翻页动画交接才有显式目标。手势接管后即便旧 Future 尚未完成也按松手点选页。
    final target = _scroll!.isDriven ? _animation?.to : null;
    final page = target == null ? (pixels / extent + (speed.abs() < 50 ? 0 : speed.sign * .5)).round() : _index(target);
    return (target: page * extent, scale: () => _extent / extent);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final vertical = widget.scrollDirection == .vertical;
      final viewport = vertical ? box.maxHeight : box.maxWidth;
      if (!viewport.isFinite) throw FlutterError('PageView 的翻页方向需要有限的视口尺寸。');
      _collapsed = viewport <= 0;
      final scroll = _scroll;
      // 翻页 Future 在交给弹簧时就已完成，手势吸附更没有 _animation。
      // 零宽时仍让原宿主持有目标和时钟，直到停稳保存页码或被新输入接管。
      final snapping = scroll != null && scroll.snap != null && scroll.isFlinging;
      if (_collapsed && _animation == null && !snapping) {
        _detach();
        return const SizedBox.shrink();
      }
      // 临时收缩到零时，保留原时钟和最近一次有效的页长，避免中途完成请求或用零作除数。
      final extent = _collapsed ? _extent : viewport * (widget.controller?.viewportFraction ?? 1);
      // 换宽、换轴或换比例时，按变化前的实际页内进度修正，不产生一次虚假的翻页事件。
      if (_animation case final animation? when !_collapsed) {
        // 当前布局尚未提交行程；不留白时末页最多只能与窗口尾缘对齐。
        final end = _count * extent - (widget.padEnds ? extent : viewport);
        animation.pixels
          ..begin = animation.from * extent
          ..end = end.clamp(0.0, _index(animation.to) * extent);
      }
      if (scroll != null && extent != _extent) {
        scroll.correctLayout(scroll.offset / _extent * extent - scroll.offset);
      }
      _extent = extent;
      final pad = widget.padEnds ? (viewport - extent) / 2 : 0.0;
      final items = VirtualList.builder(
        itemCount: _count,
        // 只给页面段居中，不能让整组内容的阅读锚再补一次首尾留白变化。
        padding: pad <= 0
            ? .zero
            : vertical
            ? .symmetric(vertical: pad)
            : .symmetric(horizontal: pad),
        scrollCacheExtent: widget.scrollCacheExtent,
        itemExtent: extent,
        findChildIndexCallback: widget.findChildIndexCallback,
        itemBuilder: widget.itemBuilder ?? (_, i) => widget.children[i],
      );
      return Scroll(
        scrollAxis: widget.scrollDirection,
        reverse: widget.reverse,
        physics: widget.physics,
        scrollBehavior: widget.scrollBehavior,
        dragStartBehavior: widget.dragStartBehavior,
        initialPixels: _savedPage.value * extent,
        keepOffset: false,
        hitTestBehavior: widget.hitTestBehavior,
        overscrollBuilder: widget.overscrollBuilder,
        clipBehavior: widget.clipBehavior,
        scrollbar: const NoScrollbar(),
        semanticChildCount: _count,
        builder: _bind,
        children: [items],
      );
    },
  );

  @override
  void dispose() {
    _detach();
    _savedPage.dispose();
    super.dispose();
  }
}
