import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart' as core show Scrollbar, ScrollHostPosition;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../components.dart' show FrameScope;
import 'skin.dart';

/// 经典桌面滚动框。包住一个列表或双轴视口即可，内容可完整显示时自动让出轨道。
///
/// 只装饰最近一层滚动位置。滑块、翻页和滚动活动仍由内核管理，不新建第二个视口。
/// [top]、[left] 可避开固定表头、行号等不参与滚动的区域。
/// [fixedTracks] 指定常驻的轨道。内容未溢出时保留灰色箭头，不响应翻页和拖动。
/// 轨道元素的 [MetaData.metaData] 是当前滚动框，外部框选和拖放可以排除轨道。
class const WinScrollFrame({
  super.key,
  required final Widget child,
  final double top = 0,
  final double left = 0,
  final double verticalStep = 24,
  final double horizontalStep = 40,
  final Set<Axis> fixedTracks = const {},
}) extends StatefulWidget {
  this : assert(top >= 0 && left >= 0), assert(verticalStep > 0 && horizontalStep > 0);
  static const double thickness = 17;

  @override
  State<WinScrollFrame> createState() => _FrameState();
}

class _Link {
  final target = GlobalKey();
  ScrollableState? owner;
  ScrollPosition? position;
  bool visible = false;

  bool get attached => owner != null && owner!.mounted && owner!.position == position;
  double get overflow {
    final p = position;
    if (!attached || p == null || !p.hasContentDimensions || !p.hasViewportDimension || p.viewportDimension <= 0) {
      return 0;
    }
    final range = p.maxScrollExtent - p.minScrollExtent;
    return range.isFinite ? range : 0;
  }

  void relay(Notification event) {
    final context = target.currentContext;
    if (context != null) event.dispatch(context);
  }
}

class _FrameState extends State<WinScrollFrame> {
  final _x = _Link(), _y = _Link();
  static const _bar = WinScrollFrame.thickness;

  /// 两条轨道可能互相挤出溢出。先计算还原两条轨道后的结果，再将必须保留的一侧计入另一轴。
  void _sync() {
    if (!mounted) return;
    final x = _x.overflow, y = _y.overflow;
    final fixedX = widget.fixedTracks.contains(Axis.horizontal);
    final fixedY = widget.fixedTracks.contains(Axis.vertical);
    final mainX = x > (_y.visible && !fixedY ? _bar : 0) + .01;
    final mainY = y > (_x.visible && !fixedX ? _bar : 0) + .01;
    final hor = mainX || (!fixedY && mainY && x > .01);
    final ver = mainY || (!fixedX && mainX && y > .01);
    if (_x.visible == hor && _y.visible == ver) return;
    setState(() {
      _x.visible = hor;
      _y.visible = ver;
    });
  }

  bool _route(Notification notification) {
    if (notification case ScrollMetricsNotification(depth: 0, :final context, :final metrics)) {
      final owner = Scrollable.maybeOf(context, axis: metrics.axis);
      if (owner == null || !owner.mounted) return false;
      final link = metrics.axis == Axis.vertical ? _y : _x;
      if (link.position != owner.position) {
        link.owner = owner;
        link.position = owner.position;
        if (link.visible) setState(() {});
      }
      _sync();
      link.relay(notification);
    } else if (notification case ScrollNotification(depth: 0, :final metrics)) {
      (metrics.axis == Axis.vertical ? _y : _x).relay(notification);
    }
    return false;
  }

  @override
  void didUpdateWidget(WinScrollFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 若列表被空态替换，它卸载时不会再发最后一次尺寸变化通知。
    final changed = oldWidget.fixedTracks != widget.fixedTracks;
    if (changed || _x.visible || _y.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (changed || _x.visible && !_x.attached || _y.visible && !_y.attached)) _sync();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final v = widget.fixedTracks.contains(Axis.vertical) || _y.visible && _y.attached;
    final h = widget.fixedTracks.contains(Axis.horizontal) || _x.visible && _x.attached;
    final track = Color(skin.dark ? 0xff292929 : 0xfff0f0f0);
    Widget region(Widget child) => MetaData(metaData: widget, behavior: HitTestBehavior.opaque, child: child);
    Widget rail(_Link link, Axis axis, double step) {
      if (link.visible && link.attached) {
        return region(_Rail(key: ObjectKey(link.position), link: link, track: track, step: step));
      }
      Widget arrow(int turns) => Flexible(
        child: SizedBox.square(
          dimension: _bar,
          child: Center(
            child: RotatedBox(
              quarterTurns: turns,
              child: CustomPaint(size: const Size(8, 4), painter: _Arrow(skin.muted.withValues(alpha: .45))),
            ),
          ),
        ),
      );
      return region(
        ColoredBox(
          color: track,
          child: Flex(
            direction: axis,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [arrow(axis == Axis.vertical ? 0 : 3), arrow(axis == Axis.vertical ? 2 : 1)],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.only(right: v ? _bar : 0, bottom: h ? _bar : 0),
          child: FrameScope(
            outer: Scrollable.maybeOf(context),
            child: NotificationListener<Notification>(
              onNotification: _route,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: widget.child,
              ),
            ),
          ),
        ),
        if (v)
          Positioned(
            top: widget.top,
            bottom: h ? _bar : 0,
            right: 0,
            width: _bar,
            child: rail(_y, Axis.vertical, widget.verticalStep),
          ),
        if (h)
          Positioned(
            left: widget.left,
            right: v ? _bar : 0,
            bottom: 0,
            height: _bar,
            child: rail(_x, Axis.horizontal, widget.horizontalStep),
          ),
        if (v && h)
          Positioned(
            bottom: 0,
            right: 0,
            height: _bar,
            width: _bar,
            child: region(ColoredBox(color: track)),
          ),
      ],
    );
  }
}

/// 仅暴露单个已经挂载的滚动位置。不能 dispose、重新 attach 或跳转同一控制器的其它视口。
class _Port extends ScrollController {
  _Port(this.source);
  final ScrollPosition source;
  @override
  Iterable<ScrollPosition> get positions => [source];
}

class const _Rail({super.key, required final _Link link, required final Color track, required final double step})
    extends StatefulWidget {
  @override
  State<_Rail> createState() => _RailState();
}

class _RailState extends State<_Rail> {
  late final _port = _Port(widget.link.position!);

  @override
  void dispose() {
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = ControlSkin.of(context).dark;
    final position = _port.source;
    final axis = position.axis;
    final vertical = axis == Axis.vertical;
    final details = ScrollableDetails(controller: _port, direction: position.axisDirection);
    return LayoutBuilder(
      builder: (context, limits) {
        final length = vertical ? limits.maxHeight : limits.maxWidth;
        final extent = math.min(WinScrollFrame.thickness, length / 3.5);
        final rail = core.Scrollbar(
          alwaysVisible: true,
          radius: 0,
          thickness: WinScrollFrame.thickness,
          mainAxisMargin: extent,
          minThumbLength: 12,
          thumbColor: Color(dark ? 0xff565656 : 0xffcdcdcd),
          hoverColor: Color(dark ? 0xff737373 : 0xffa6a6a6),
          dragColor: Color(dark ? 0xff919191 : 0xff606060),
        );
        return ColoredBox(
          color: widget.track,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NotificationListener<Notification>(
                onNotification: (n) => n is ScrollNotification || n is ScrollMetricsNotification,
                child: rail.build(context, SizedBox.expand(key: widget.link.target), details),
              ),
              for (final first in [true, false])
                Positioned(
                  top: vertical && !first ? null : 0,
                  bottom: vertical && first ? null : 0,
                  left: !vertical && !first ? null : 0,
                  right: !vertical && first ? null : 0,
                  width: vertical ? null : extent,
                  height: vertical ? extent : null,
                  child: _StepButton(axis: axis, first: first, step: widget.step, link: widget.link),
                ),
            ],
          ),
        );
      },
    );
  }
}

class const _StepButton({
  required final Axis axis,
  required final bool first,
  required final double step,
  required final _Link link,
}) extends StatefulWidget {
  @override
  State<_StepButton> createState() => _StepState();
}

class _StepState extends State<_StepButton> {
  int? _pointer;
  bool _over = false;
  Timer? _repeat;

  void _step() {
    if (!widget.link.attached) return;
    final p = widget.link.position!;
    final forward = widget.first == axisDirectionIsReversed(p.axisDirection);
    final target = (p.pixels + (forward ? widget.step : -widget.step)).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (target != p.pixels) p.jumpTo(target);
  }

  void _press(PointerDownEvent e) {
    if (_pointer != null || e.buttons != kPrimaryButton) return;
    setState(() {
      _pointer = e.pointer;
      _over = true;
    });
    _step();
    _repeat = Timer(const Duration(milliseconds: 370), () {
      _repeat = Timer.periodic(const Duration(milliseconds: 55), (_) {
        if (_over) _step();
      });
    });
  }

  void _stop(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _repeat?.cancel();
    setState(() {
      _pointer = null;
      _over = e.kind == .mouse && e is PointerUpEvent && (Offset.zero & context.size!).contains(e.localPosition);
    });
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vertical = widget.axis == Axis.vertical;
    final label = vertical ? (widget.first ? '向上滚动' : '向下滚动') : (widget.first ? '向左滚动' : '向右滚动');
    final pressed = _pointer != null && _over;
    return Semantics(
      label: label,
      button: true,
      onTap: _step,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _over = true),
        onExit: (_) => setState(() => _over = false),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _press,
          onPointerUp: _stop,
          onPointerCancel: _stop,
          onPointerSignal: (signal) {
            if (!widget.link.attached) return;
            final p = widget.link.position!;
            if (p is core.ScrollHostPosition) {
              p.handlePointerSignal(signal);
            } else if (signal is PointerScrollEvent) {
              p.pointerScroll(signal.scrollDelta.dy);
            }
          },
          child: ColoredBox(
            color: pressed
                ? const Color(0xff606060)
                : _over
                ? Color(skin.dark ? 0xff4c4c4c : 0xffdadada)
                : const Color(0x00000000),
            child: Center(
              child: RotatedBox(
                quarterTurns: vertical ? (widget.first ? 0 : 2) : (widget.first ? 3 : 1),
                child: CustomPaint(
                  size: const Size(8, 4),
                  painter: _Arrow(pressed ? const Color(0xffffffff) : skin.muted),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Arrow extends CustomPainter {
  const _Arrow(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Arrow oldDelegate) => oldDelegate.color != color;
}
