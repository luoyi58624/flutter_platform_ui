part of 'index.dart';

/// 内容条。空间够用时只显示内容，溢出后提供翻页按钮，并支持鼠标滚轮、
/// 触摸拖动以及通过 [scrollKey] 定位。子级自行决定主轴长度（如最小尺寸的 Row 或 Column）。
///
/// [label] 用于辅助功能描述，例如“向后滚动桌面”。[foreground] 可匹配浮层的前景色。
class const WinScrollStrip({
  super.key,
  required final Widget child,
  final Axis axis = Axis.horizontal,

  /// 需要从外部显露条目时传入内部单轴视口的状态键。
  final GlobalKey<ScrollState>? scrollKey,
  final bool keepOffset = true,
  final VoidCallback? onDimensions,
  final String label = '内容',
  final Color? foreground,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _OverflowStrip(
    key: ValueKey(axis),
    axis: axis,
    height: 32,
    flat: true,
    label: label,
    foreground: foreground,
    onDimensions: onDimensions,
    strip: Scroll(key: scrollKey, keepOffset: keepOffset, scrollAxis: axis, primary: false, children: [child]),
  );
}

/// 只监听紧邻的视口。基础页签自行管理滚动位置和键盘逻辑，普通条带使用自己的视口。
class const _OverflowStrip({
  super.key,
  final Axis axis = Axis.horizontal,
  required final Widget strip,
  final VoidCallback? onDimensions,
  required final double height,
  final bool flat = false,
  final String? label,
  final Color? foreground,
}) extends StatefulWidget {
  @override
  State<_OverflowStrip> createState() => _OverflowStripState();
}

class _OverflowStripState extends State<_OverflowStrip> {
  bool get _tabs => widget.label == null;
  double get _width => _tabs ? 36 : 48;
  bool get _vertical => widget.axis == .vertical;
  double get _reserved => _vertical ? 24 : _width;
  ScrollState? _scroll;

  bool _metrics(ScrollMetricsNotification n, double reserved) {
    if (n.metrics.axis != widget.axis) return false;
    final state = FrameScope.source(context, n);
    if (state == null || state.axis != widget.axis) return false;
    final overflow = n.metrics.maxScrollExtent - n.metrics.minScrollExtent;
    final next = overflow > reserved + .01 && n.metrics.viewportDimension + reserved >= _reserved + 30 ? state : null;
    if (_scroll != next) {
      _unbind();
      _scroll = next;
      next?.dimensionsListenableOf(widget.axis).addListener(_check);
    }
    if (next != null || reserved != 0) setState(() {});
    widget.onDimensions?.call();
    return false;
  }

  /// 移接或卸载可能不再有尺寸通知，不能让按钮继续操作已离开条带的宿主。
  void _check() {
    final state = _scroll;
    if (state == null || !mounted) return;
    if (state.mounted && state.dimensionsListenableOf(widget.axis).value != null) {
      final scope = state.context.getInheritedWidgetOfExactType<FrameScope>();
      if (scope != null && scope.owner == context && Scroll.maybeOf(state.context) == scope.outer) return;
    }
    _unbind();
    void clear() {
      if (mounted && _scroll == null) setState(() {});
    }

    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == .persistentCallbacks) {
      binding.addPostFrameCallback((_) => clear());
    } else {
      clear();
    }
  }

  void _unbind() {
    final state = _scroll;
    _scroll = null;
    if (state != null && state.mounted) state.dimensionsListenableOf(widget.axis).removeListener(_check);
  }

  @override
  void dispose() {
    _unbind();
    super.dispose();
  }

  /// 偏移量逐帧变化，但翻页按钮只关心能否前后滚动。外观或视口变化时随外层重新构造。
  Widget _buttons(ScrollState state) {
    final skin = ControlSkin.of(context);
    final rtl = Directionality.of(context) == .rtl;
    Widget arrow(bool next, bool enabled) {
      return WinCommandButton(
        semanticLabel: '${_vertical ? (next ? '向下' : '向上') : (next ? '向后' : '向前')}滚动${widget.label ?? '页签'}',
        style: .new(
          width: _width / 2,
          height: _vertical ? _reserved : widget.height - 3,
          bgColor: widget.flat ? null : .new(skin.dark ? 0xff383838 : 0xfff0f0f0),
          border: widget.flat ? null : .all(borderColor: skin.edge),
        ),
        onPressed: !enabled
            ? null
            : () {
                if (_scroll != state || !state.mounted) return;
                final delta = state.viewportDimension * (next ? .7 : -.7);
                state.jumpBy(delta);
              },
        child: WinIcon(
          _vertical ? (next ? .down : .up) : (next == rtl ? .left : .right),
          size: 11,
          color: widget.foreground ?? skin.ink,
        ),
      );
    }

    (bool, bool)? previous;
    late Widget buttons;
    return ListenableBuilder(
      listenable: state.offsetListenable,
      builder: (_, _) {
        final edges = (state.extentBefore >= .01, state.extentAfter >= .01);
        if (edges != previous) {
          previous = edges;
          buttons = Row(mainAxisSize: .min, children: [arrow(false, edges.$1), arrow(true, edges.$2)]);
        }
        return buttons;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // 收到新宿主的首次尺寸时，旧宿主可能刚卸载；按本次实际预留的宽度还原可用空间。
    final reserved = _scroll == null ? 0.0 : _reserved;
    return Stack(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(end: _vertical ? 0 : reserved, bottom: _vertical ? reserved : 0),
          child: FrameScope(
            owner: context,
            outer: Scroll.maybeOf(context),
            child: Div(
              event: _vertical
                  ? null
                  : .new(
                      behavior: .translucent,
                      onPointerSignal: (event) {
                        final input = event.pointerEvent;
                        final delta = event.remainingDelta;
                        if (input is! PointerScrollEvent || delta.dy == 0 || delta.dx != 0) return;
                        _scroll?.handlePointerSignal(.horizontal, input, event, verticalAsHorizontal: true);
                      },
                    ),
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (n) => _metrics(n, reserved),
                child: widget.strip,
              ),
            ),
          ),
        ),
        if (_scroll case final state?)
          PositionedDirectional(
            end: 0,
            start: _vertical ? 0 : null,
            top: _tabs || _vertical ? null : 0,
            bottom: _tabs ? 1 : 0,
            child: Center(
              child: FittedBox(fit: .scaleDown, child: _buttons(state)),
            ),
          ),
      ],
    );
  }
}
