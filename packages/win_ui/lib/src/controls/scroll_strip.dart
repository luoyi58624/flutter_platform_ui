part of 'tabs.dart';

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
    strip: Scroll(key: scrollKey, keepOffset: keepOffset, scrollDirection: axis, primary: false, child: child),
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
  ScrollHostPosition? _position;

  void _metrics(ScrollHostPosition metrics) {
    if (metrics.axis != widget.axis) return;
    widget.onDimensions?.call();
    final reserved = _position == null ? 0.0 : _reserved;
    final overflow = metrics.maxScrollExtent - metrics.minScrollExtent;
    final next = overflow > reserved + .01 && metrics.viewportDimension + reserved >= _reserved + 30 ? metrics : null;
    if (mounted && next != _position) setState(() => _position = next);
  }

  Widget _buttons(ScrollHostPosition position) => ListenableBuilder(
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
          outer: ScrollScope.maybeOf(context),
          child: Div(
            event: _vertical
                ? null
                : .new(
                    behavior: .translucent,
                    onPointerSignal: (event) {
                      final pos = _position;
                      final delta = event.remainingDelta;
                      if (pos == null || event.pointerEvent is! PointerScrollEvent || delta.dy == 0 || delta.dx != 0) {
                        return;
                      }
                      if ((delta.dy > 0 ? pos.extentAfter : pos.extentBefore) <= .01) return;
                      event.consumePrimaryDelta(.vertical, delta.dy);
                      pos.pointerScroll(delta.dy);
                    },
                  ),
            child: ScrollObserver(onDimensions: _metrics, child: widget.strip),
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
