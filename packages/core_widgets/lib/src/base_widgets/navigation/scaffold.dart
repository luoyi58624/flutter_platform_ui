import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// 占满可用空间的页面。顶栏和底栏按实际高度布局，绘制在正文上方。
/// 布局不依赖组件预设，各栏自行决定外观与安全区。
class const Scaffold({
  super.key,

  /// 整页样式。背景色默认取 [Tokens.bgColor]，变量由顶栏、正文和底栏共同继承。
  final Style? style,

  /// 顶栏，自行处理顶部安全区。
  final Widget? appBar,

  /// 正文，默认占据顶栏和底栏之间的可用空间。
  final Widget? body,

  /// 预留的侧边栏，目前不参与布局。
  final Widget? sidebar,

  /// 底栏，自行处理底部安全区。
  final Widget? footer,

  /// 正文默认避让左右安全区，以及没有顶栏或底栏接管的上下安全区。
  ///
  /// [extendBodyBehindAppBar] 和 [extendBody] 分别让正文铺到顶边和底边。
  /// 延伸的边或关闭本选项时，未消费的安全区仍可通过 [MediaQuery.paddingOf] 读取。
  /// 不影响各栏自身的安全区或 [resizeToAvoidBottomInset]。
  final bool safeArea = true,

  /// 键盘弹出时缩小正文，底栏仍固定在页面底部。
  final bool resizeToAvoidBottomInset = true,

  /// 正文延伸到底栏后方。
  final bool extendBody = false,

  /// 正文延伸到顶栏后方。
  final bool extendBodyBehindAppBar = false,
}) extends StatefulWidget {
  /// 读取最近的页面作用域。页面外返回 null；事件回调中可用 listen: false 只读不订阅。
  static ScaffoldScope? maybeOf(BuildContext context, {bool listen = true}) => listen
      ? context.dependOnInheritedWidgetOfExactType<ScaffoldScope>()
      : context.getInheritedWidgetOfExactType<ScaffoldScope>();

  /// 读取当前区域，通过 [ScaffoldScope.state] 访问整页状态和布局尺寸。
  static ScaffoldScope of(BuildContext context, {bool listen = true}) =>
      maybeOf(context, listen: listen) ?? (throw FlutterError('Scaffold.of(context) 未找到祖先 Scaffold。'));

  // 根浮层与页面是兄弟节点，按浮层隔离底栏信息，不持有全局页面引用。
  static final _footers = Expando<_OverlayFooters>();
  static _OverlayFooters _footersOf(OverlayState overlay) => _footers[overlay] ??= _OverlayFooters();

  /// 供页面树外的消息等浮层监听当前页面的底栏高度，已包含底栏自身的安全区。
  static ValueListenable<double> footerHeightOf(OverlayState overlay) => _footersOf(overlay);

  @override
  ScaffoldState createState() => ScaffoldState();
}

/// 页面配置可在构建时读取。尺寸是最近一次布局的快照，首次布局前或对应区域缺失时为 null。
/// 仅尺寸变化不会触发后代重建；需要本帧尺寸时请在布局完成后读取。
class ScaffoldState extends State<Scaffold> {
  /// 是否提供了顶栏。
  bool get hasAppBar => widget.appBar != null;

  /// 是否提供了底栏。
  bool get hasFooter => widget.footer != null;

  /// 是否传入了预留的侧边栏参数。
  bool get hasSidebar => widget.sidebar != null;

  Size? _size, _appBarSize, _bodySize, _footerSize;

  /// 页面布局区域的尺寸。
  Size? get size => _size;

  /// 顶栏实际占用的尺寸，包含顶栏自身处理的安全区。
  Size? get appBarSize => _appBarSize;

  /// 正文槽位扣除顶栏、底栏和键盘后的尺寸，包含 [Scaffold.safeArea] 留白。
  Size? get bodySize => _bodySize;

  /// 底栏实际占用的尺寸，包含底栏自身处理的安全区。
  Size? get footerSize => _footerSize;

  _OverlayFooters? _footers;
  final _under = ValueNotifier(false);

  /// 正文是否已从视觉顶部滚开，供顶栏切换样式。
  ValueListenable<bool> get scrolledUnder => _under;

  void _observe(ScrollState state, Axis axis) {
    if (axis != .vertical) return;
    final range = state.dimensionsOf(axis);
    if (range == null) return;
    final y = state.offset2D.dy;
    _under.value = state.axisDirectionOf(axis) == .up ? y < range.max : y > range.min;
  }

  @override
  void dispose() {
    _under.dispose();
    super.dispose();
  }

  void _attachFooter(_OverlayFooters? next) {
    if (identical(next, _footers)) return;
    _footers?.update(this, 0);
    _footers = next;
    next?.update(this, _footerSize?.height ?? 0);
  }

  @override
  void deactivate() {
    _attachFooter(null);
    super.deactivate();
  }

  /// 先扣除布局已避让的栏和键盘，再让正文消费剩余安全区。
  Widget _buildBody(Widget child, MediaQueryData? media) {
    if (media == null) return child;
    final safe = widget.safeArea;
    return MediaQuery(
      data: media
          .removePadding(
            removeTop: hasAppBar && !widget.extendBodyBehindAppBar,
            removeBottom: hasFooter && !widget.extendBody,
          )
          .removeViewInsets(removeBottom: widget.resizeToAvoidBottomInset),
      // 只切换各边的避让，不在开关变化时重新挂载正文。
      child: SafeArea(
        left: safe,
        top: safe && !widget.extendBodyBehindAppBar,
        right: safe,
        bottom: safe && !widget.extendBody,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overlay = hasFooter && ModalRoute.isCurrentOf(context) != false && TickerMode.valuesOf(context).enabled
        ? Overlay.maybeOf(context, rootOverlay: true)
        : null;
    _attachFooter(overlay == null ? null : Scaffold._footersOf(overlay));
    final media = MediaQuery.maybeOf(context);
    // 页面可以是首个 Div；只在缺少显式底色时订阅主题变量。
    final Style style = widget.style ?? const .new();
    final pageStyle = style.bgColor == null ? style.copyWith(bgColor: StyleContext(context).bgColor) : style;
    return ScaffoldScope._(
      state: this,
      style: pageStyle,
      child: Div(
        style: pageStyle,
        // 顶栏与正文是兄弟节点，通过共同的观察器传递滚动通知。
        child: ScrollObserver(
          onScroll: _observe,
          onDimensions: _observe,
          child: CustomMultiChildLayout(
            delegate: _PageLayout(
              this,
              extendTop: widget.extendBodyBehindAppBar,
              extendBottom: widget.extendBody,
              keyboard: widget.resizeToAvoidBottomInset ? media?.viewInsets.bottom ?? 0 : 0,
            ),
            // 先绘制正文，让顶栏和底栏的投影落在正文上。
            children: [
              if (widget.body case final child?) LayoutId(id: _Slot.body, child: _buildBody(child, media)),
              if (widget.appBar case final bar?)
                LayoutId(
                  id: _Slot.appBar,
                  child: ScaffoldScope._(state: this, style: pageStyle, inAppBar: true, child: bar),
                ),
              if (widget.footer case final bar?) LayoutId(id: _Slot.footer, child: bar),
            ],
          ),
        ),
      ),
    );
  }
}

/// 同一帧可能同时替换页面和底栏，布局完成后只发布一次最终高度。
class _OverlayFooters extends ValueNotifier<double> {
  _OverlayFooters() : super(0);

  final _heights = <ScaffoldState, double>{};
  bool _scheduled = false;

  void update(ScaffoldState state, double height) {
    if ((_heights[state] ?? 0) == height) return;
    if (height == 0) {
      _heights.remove(state);
    } else {
      _heights[state] = height;
    }
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      value = _heights.values.fold<double>(0, math.max);
    });
  }
}

/// 页面和顶栏共用的作用域，位置属于当前子树而非整页状态。
class ScaffoldScope extends InheritedWidget {
  const ScaffoldScope._({required this.state, required this.style, this.inAppBar = false, required super.child});

  /// 当前区域所属的页面状态。
  final ScaffoldState state;

  /// 页面实际使用的样式，包含主题补齐的底色，供半透明顶栏计算前景色。
  final Style style;

  /// 当前节点是否位于最近一层脚手架的 appBar 槽位中。
  final bool inAppBar;

  @override
  bool updateShouldNotify(ScaffoldScope oldWidget) => true;
}

enum _Slot { body, appBar, footer }

class _PageLayout extends MultiChildLayoutDelegate {
  _PageLayout(this.state, {required this.extendTop, required this.extendBottom, required this.keyboard});

  final ScaffoldState state;
  final bool extendTop;
  final bool extendBottom;
  final double keyboard;

  @override
  void performLayout(Size size) {
    final bar = BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height);
    state._size = size;
    state._appBarSize = hasChild(_Slot.appBar) ? layoutChild(_Slot.appBar, bar) : null;
    final top = state._appBarSize?.height ?? 0;
    if (state._appBarSize != null) positionChild(_Slot.appBar, Offset.zero);
    state._footerSize = hasChild(_Slot.footer)
        ? layoutChild(_Slot.footer, bar.copyWith(maxHeight: size.height - top))
        : null;
    final bottom = state._footerSize?.height ?? 0;
    state._footers?.update(state, bottom);
    if (state._footerSize != null) positionChild(_Slot.footer, Offset(0, size.height - bottom));
    if (!hasChild(_Slot.body)) {
      state._bodySize = null;
      return;
    }
    final start = extendTop ? 0.0 : top;
    // 键盘和底栏都从页面底边算起，重叠部分只扣一次。
    final inset = extendBottom ? keyboard : math.max(keyboard, bottom);
    final height = math.max(0.0, size.height - start - inset);
    state._bodySize = layoutChild(_Slot.body, BoxConstraints.tight(Size(size.width, height)));
    positionChild(_Slot.body, Offset(0, start));
  }

  @override
  bool shouldRelayout(_PageLayout oldDelegate) =>
      extendTop != oldDelegate.extendTop ||
      extendBottom != oldDelegate.extendBottom ||
      keyboard != oldDelegate.keyboard;
}
