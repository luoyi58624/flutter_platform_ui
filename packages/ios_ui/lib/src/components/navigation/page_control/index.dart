import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart' show PageDriver, PageView;
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 分页指示器的底板何时可见。高对比度下使用实色。
enum CupertinoPageControlBackgroundStyle {
  /// 仅在滑选期间显示。
  automatic,

  /// 始终显示，适合覆盖照片等内容。
  always,

  /// 仅显示圆点。
  never,
}

/// 横向分页视口，使用内核的 [PageView] 处理拖动、回弹、按需构建和历史位置。
/// 圆点随分数页码移动，点击或按住圆点滑选可以反向驱动页面。
class CupertinoPageView extends StatefulWidget {
  /// 显示已有的页面列表。控制器由外部传入时采用它的初始页。
  const CupertinoPageView({
    super.key,
    required this.children,
    this.controller,
    this.initialPage = 0,
    this.onPageChanged,
    this.showPageControl = true,
    this.overlayPageControl = false,
    this.indicatorColor,
    this.semanticLabel,
    this.restorationId,
  }) : itemBuilder = null,
       itemCount = null,
       assert(initialPage >= 0);

  /// 只构建视口需要的页面。
  const CupertinoPageView.builder({
    super.key,
    required IndexedWidgetBuilder this.itemBuilder,
    required int this.itemCount,
    this.controller,
    this.initialPage = 0,
    this.onPageChanged,
    this.showPageControl = true,
    this.overlayPageControl = false,
    this.indicatorColor,
    this.semanticLabel,
    this.restorationId,
  }) : children = const [],
       assert(initialPage >= 0),
       assert(itemCount >= 0);

  /// 现成页面。按需构建时为空。
  final List<Widget> children;

  /// 按索引构建的页面与总数。
  final IndexedWidgetBuilder? itemBuilder;
  final int? itemCount;

  /// 外部控制器，可共享、跳转或读取分数页码；由创建者释放。
  final PageDriver? controller;

  /// 仅在使用内部控制器时指定起始页。
  final int initialPage;

  /// 实际翻页经过中线时报告最接近的页码。
  final ValueChanged<int>? onPageChanged;

  /// 显示内置圆点。默认在正文下方，开启覆盖时浮在页面底部。
  final bool showPageControl, overlayPageControl;

  /// 当前页圆点颜色和指示器读屏名称。
  final Color? indicatorColor;
  final String? semanticLabel;

  /// 传给分页视口的状态恢复标识。
  final String? restorationId;

  @override
  State<CupertinoPageView> createState() => _PageViewState();
}

class _PageViewState extends State<CupertinoPageView> {
  PageDriver? _owned;
  PageDriver get _driver => widget.controller ?? (_owned ??= .new(initialPage: widget.initialPage));

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.itemCount ?? widget.children.length;
    if (count == 0) return const SizedBox.shrink();
    final driver = _driver;
    final body = PageView.builder(
      controller: driver,
      itemCount: count,
      itemBuilder: widget.itemBuilder ?? (_, index) => widget.children[index],
      onPageChanged: widget.onPageChanged,
      restorationId: widget.restorationId,
    );
    final visible = widget.showPageControl && count > 1;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    // 仅更新指示器，页面的创建和复用仍由虚拟视口管理。
    // 视口在布局时才附着控制器并恢复 PageStorage。等前一个子节点排好后再首次读取实际页码。
    final control = LayoutBuilder(
      builder: (_, _) => AnimatedBuilder(
        animation: driver,
        builder: (_, _) {
          final progress = driver.page ?? driver.initialPage.toDouble();
          return CupertinoPageControl(
            numberOfPages: count,
            currentPage: progress.round().clamp(0, count - 1),
            progress: progress,
            activeColor: widget.indicatorColor,
            semanticLabel: widget.semanticLabel,
            backgroundStyle: widget.overlayPageControl ? .always : .automatic,
            onPageChanged: (page) {
              if (reduce) {
                driver.jumpToPage(page);
              } else {
                driver.animateToPage(page, duration: const .new(milliseconds: 280), curve: Curves.easeOutCubic);
              }
            },
          );
        },
      ),
    );
    // 切换悬浮、下置或隐藏时不得替换视口的父节点，否则会重置页码并中断正在进行的翻页。
    return Stack(
      fit: .expand,
      children: [
        Positioned.fill(bottom: visible && !widget.overlayPageControl ? 44 : 0, child: body),
        if (visible) Positioned(left: 0, right: 0, bottom: widget.overlayPageControl ? 8 : 0, child: control),
      ],
    );
  }
}

/// 受控的页码指示器。可点击、按住拖选、用方向键或读屏调节，松手后才切页。
class CupertinoPageControl extends StatefulWidget {
  /// 零页不占空间。页数较多时仅显示当前页附近的圆点，边缘小圆点表示还有更多。
  const CupertinoPageControl({
    super.key,
    required this.numberOfPages,
    this.currentPage = 0,
    this.progress,
    this.onPageChanged,
    this.hidesForSinglePage = true,
    this.maxVisibleDots = 7,
    this.backgroundStyle = .automatic,
    this.activeColor,
    this.inactiveColor,
    this.semanticLabel,
    this.pageLabel,
    this.focusNode,
  }) : assert(numberOfPages >= 0),
       assert(maxVisibleDots >= 3);

  /// 页面总数。
  final int numberOfPages;

  /// 当前页，从 0 开始。删除页面后超出范围的页码只在显示时修正。
  final int currentPage;

  /// 可选的分数页码，用于翻页途中在相邻圆点之间过渡，不改变提交的页码。
  final double? progress;

  /// 用户确认不同页码后通知。未传入时只读。
  final ValueChanged<int>? onPageChanged;

  /// 只有一页时隐藏控件。
  final bool hidesForSinglePage;

  /// 最多同时绘制几个圆点，默认 7。实际空间较小时还会继续减少。
  final int maxVisibleDots;

  /// 在滑动时、始终或从不显示底板。
  final CupertinoPageControlBackgroundStyle backgroundStyle;

  /// 当前圆点和其他圆点的颜色。
  final Color? activeColor, inactiveColor;

  /// 读屏控件名称。
  final String? semanticLabel;

  /// 自定义读数。参数是从 0 开始的页码与总页数。
  final String Function(int index, int total)? pageLabel;

  /// 键盘焦点由调用方持有。
  final FocusNode? focusNode;

  @override
  State<CupertinoPageControl> createState() => _ControlState();
}

typedef _PageSkin = ({double stretch, Filter? filter, Gradient? gradient, List<BoxShadow>? shadow});

class _ControlState extends State<CupertinoPageControl> with GlassSurface {
  final _area = GlobalKey();
  double? _preview;
  double _first = 0;
  int _slots = 1;
  bool _rtl = false;

  int get _end => widget.numberOfPages - 1;
  int get _current => widget.currentPage.clamp(0, _end);
  bool get _interactive => widget.onPageChanged != null && _end > 0;

  @override
  bool get needsLens => widget.backgroundStyle != .never;

  /// 手势中冻结起手窗口。手指移到视图外仍可按相同的圆点间距继续查找更远的页面。
  double _at(Offset global) {
    final box = _area.currentContext!.findRenderObject()! as RenderBox;
    if (box.size.width == 0) return _current.toDouble();
    final x = box.globalToLocal(global).dx / box.size.width;
    return (_first + (_rtl ? 1 - x : x) * _slots - .5).clamp(0.0, _end.toDouble());
  }

  void _track(Offset? position) {
    if (!mounted) return;
    final next = position == null || !_interactive ? null : _at(position);
    if (next != _preview) setState(() => _preview = next);
  }

  void _select(int page) {
    if (!_interactive || page < 0 || page > _end || page == _current) return;
    widget.onPageChanged!(page);
  }

  void _key(KeyEventDetails event) {
    if (!_interactive || event.defaultPrevented) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.home) {
      _select(0);
    } else if (key == LogicalKeyboardKey.end) {
      _select(_end);
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      _select(_current + ((key == LogicalKeyboardKey.arrowRight) != _rtl ? 1 : -1));
    } else {
      return;
    }
    event.preventDefault();
  }

  String _label(int page) =>
      widget.pageLabel?.call(page, widget.numberOfPages) ?? '${page + 1} / ${widget.numberOfPages}';

  @override
  void didUpdateWidget(CupertinoPageControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_interactive || oldWidget.numberOfPages != widget.numberOfPages) _preview = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_end < 0 || (_end == 0 && widget.hidesForSinglePage)) return const SizedBox.shrink();
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final vars = Div.of(context);
    final tint = widget.activeColor ?? vars.textColor;
    final muted = widget.inactiveColor ?? tint.withValues(alpha: contrast ? .45 : .24);
    _rtl = Directionality.of(context) == .rtl;
    final progress = widget.progress;
    final page = (_preview ?? (progress?.isFinite == true ? progress! : _current.toDouble())).clamp(
      0.0,
      _end.toDouble(),
    );
    final background = widget.backgroundStyle == .always || widget.backgroundStyle == .automatic && _preview != null;
    final canNext = _interactive && _current < _end;
    final canBack = _interactive && _current > 0;
    return LayoutBuilder(
      builder: (_, constraints) {
        final capacity = constraints.hasBoundedWidth
            ? math.max(1, (constraints.maxWidth / 16).floor())
            : widget.maxVisibleDots;
        _slots = math.min(widget.numberOfPages, math.min(capacity, widget.maxVisibleDots));
        // 真实翻页时圆点窗口逐像素平移。若按四舍五入后的页码换窗，越过中线会跳一整个点。
        final limit = (widget.numberOfPages - _slots).toDouble();
        if (_preview == null) _first = (page - (_slots - 1) / 2).clamp(0.0, limit);
        final start = _first.clamp(page - _slots + 1, page).clamp(0.0, limit);
        final light = (page - start + .5) * 2 / _slots - 1;
        final appearance = skin.liquid ? _ios26(vars, light, glass: background && !contrast) : _ios18;
        return Center(
          widthFactor: 1,
          heightFactor: 1,
          child: TouchActionScope(
            followAxis: .horizontal,
            onPositionChanged: _track,
            child: TouchAction(
              enabled: _interactive,
              child: Div(
                key: _area,
                focusNode: widget.focusNode,
                disabled: !_interactive,
                event: .new(
                  behavior: .opaque,
                  onTap: !_interactive
                      ? null
                      : (e) {
                          // 整排圆点共用点击区。鼠标须在同一圆点按下和松开，手指仍可短距离滑选。
                          final down = e.downEvent;
                          final page = _at(e.globalPosition).round();
                          if (down != null && down.kind == .mouse && _at(down.position).round() != page) return;
                          _select(page);
                        },
                  onKeyDown: _key,
                  onKeyRepeat: _key,
                ),
                semantics: .new(
                  container: true,
                  exclude: true,
                  properties: .new(
                    slider: true,
                    enabled: _interactive,
                    label: widget.semanticLabel,
                    value: _label(_current),
                    increasedValue: canNext ? _label(_current + 1) : null,
                    decreasedValue: canBack ? _label(_current - 1) : null,
                    onIncrease: canNext ? () => _select(_current + 1) : null,
                    onDecrease: canBack ? () => _select(_current - 1) : null,
                  ),
                ),
                style: .new(
                  width: math.max(44.0, _slots * 19.0),
                  height: 44,
                  alignment: .center,
                  borderRadius: .circular(22),
                  cursor: _interactive ? SystemMouseCursors.click : null,
                  onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
                ),
                child: Div(
                  style: .new(
                    height: _preview == null ? 28 : 34,
                    borderRadius: .circular(999),
                    bgColor: background ? vars.cardColor.withValues(alpha: contrast ? 1 : .8) : null,
                    backdropFilter: appearance.filter,
                    gradient: appearance.gradient,
                    boxShadow: appearance.shadow,
                  ),
                  child: _dots(start, page, appearance.stretch, tint, muted),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 最多绘制可见窗口和一个过渡点。相邻两点依进度交接，缩小首尾并给出继续滑动提示。
  Widget _dots(double start, double page, double stretch, Color active, Color inactive) => LayoutBuilder(
    builder: (_, box) {
      final step = box.maxWidth / _slots;
      final end = start + _slots - 1;
      Widget dot(int i) {
        final amount = (1 - (page - i).abs()).clamp(0.0, 1.0);
        final edge = math.max(start > 0 ? 1 - (i - start) : 0.0, end < _end ? 1 - (end - i) : 0.0).clamp(0.0, 1.0);
        final size = 7 - 2.5 * edge * (1 - amount) + (_preview == null ? 0 : amount * 2);
        return Positioned(
          key: ValueKey(i),
          left: (_rtl ? end - i : i - start) * step,
          width: step,
          top: 0,
          bottom: 0,
          child: Center(
            child: Div(
              style: .new(
                width: size + amount * stretch,
                height: size,
                borderRadius: .circular(999),
                bgColor: Color.lerp(inactive, active, amount),
              ),
            ),
          ),
        );
      }

      return Stack(fit: .expand, children: [for (var i = start.floor(); i <= end.ceil(); i++) dot(i)]);
    },
  );
}
