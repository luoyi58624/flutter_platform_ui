part of 'tabs.dart';

/// 内容条。空间够用时只显示内容，溢出后提供翻页按钮，并支持鼠标滚轮、
/// 触摸拖动以及通过 [controller] 定位。子级自行决定主轴长度（如最小尺寸的 Row 或 Column）。
///
/// [label] 用于辅助功能描述，例如“向后滚动桌面”。[foreground] 可匹配浮层的前景色。
class const WinScrollStrip({
  super.key,
  required final Widget child,
  final Axis axis = Axis.horizontal,
  final ScrollController? controller,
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
    strip: SingleChildScrollView(controller: controller, scrollDirection: axis, primary: false, child: child),
  );
}

/// 只监听紧邻的视口。基础页签自行管理滚动位置和键盘逻辑，普通条带使用自己的视口。
class const _OverflowStrip({
  super.key,
  final Axis axis = Axis.horizontal,
  required final Widget strip,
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
  ScrollPosition? _position;

  bool _metrics(ScrollMetricsNotification event) {
    if (event.depth != 0 || event.metrics.axis != widget.axis) return false;
    final metrics = event.metrics;
    // 将上次为按钮保留的宽度还原之后再判断，避免临界处抖动与放大后残留。
    final reserved = _position == null ? 0.0 : _reserved;
    final overflow = metrics.maxScrollExtent - metrics.minScrollExtent;
    final next = overflow > reserved + .01 && metrics.viewportDimension + reserved >= _reserved + 30
        ? Scrollable.maybeOf(event.context, axis: widget.axis)?.position
        : null;
    if (mounted && next != _position) setState(() => _position = next);
    return false;
  }

  /// 鼠标竖向滚轮在横条上翻动内容。内层已有可滚动区域时由它先消费，
  /// 到边界不抢信号，使父窗口能接着滚动。
  void _wheel(PointerSignalEvent e) {
    final pos = _position;
    if (pos == null || e is! PointerScrollEvent || e.scrollDelta.dy == 0 || e.scrollDelta.dx != 0) return;
    final delta = e.scrollDelta.dy;
    if ((delta > 0 ? pos.extentAfter : pos.extentBefore) <= .01) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      if (mounted && pos == _position) pos.pointerScroll(delta);
    });
  }

  Widget _buttons(ScrollPosition position) => ListenableBuilder(
    listenable: position,
    builder: (context, _) {
      final skin = ControlSkin.of(context);
      final rtl = Directionality.of(context) == TextDirection.rtl;
      Widget arrow(bool next) {
        final available = next ? position.extentAfter : position.extentBefore;
        return WinCommandButton(
          semanticLabel: '${_vertical ? (next ? '向下' : '向上') : (next ? '向后' : '向前')}滚动${widget.label ?? '页签'}',
          width: _width / 2,
          height: _vertical ? _reserved : widget.height - 3,
          style: core.Style(
            bgColor: widget.flat ? null : Color(skin.dark ? 0xff383838 : 0xfff0f0f0),
            border: widget.flat ? null : core.Border.all(borderColor: skin.edge),
          ),
          onPressed: available < .01
              ? null
              : () {
                  final delta = position.viewportDimension * (next ? .7 : -.7);
                  position.jumpTo((position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent));
                },
          child: WinIcon(
            _vertical ? (next ? .down : .up) : (next == rtl ? .left : .right),
            size: 11,
            color: widget.foreground ?? skin.ink,
          ),
        );
      }

      return Row(mainAxisSize: MainAxisSize.min, children: [arrow(false), arrow(true)]);
    },
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: EdgeInsetsDirectional.only(
          end: _position != null && !_vertical ? _reserved : 0,
          bottom: _position != null && _vertical ? _reserved : 0,
        ),
        child: FrameScope(
          outer: Scrollable.maybeOf(context),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerSignal: _vertical ? null : _wheel,
            child: NotificationListener<ScrollMetricsNotification>(onNotification: _metrics, child: widget.strip),
          ),
        ),
      ),
      if (_position case final position?)
        PositionedDirectional(
          end: 0,
          start: _vertical ? 0 : null,
          top: _tabs || _vertical ? null : 0,
          bottom: _tabs ? 1 : 0,
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: _buttons(position)),
          ),
        ),
    ],
  );
}
