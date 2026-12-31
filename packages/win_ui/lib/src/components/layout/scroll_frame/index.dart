import 'dart:async';
import 'dart:math' as math;

import 'package:core_widgets/cores.dart' as core show Div, Positioned, Scroll, ScrollState, Scrollbar, Stack;
import 'package:flutter/gestures.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart' show FrameScope;
import '../../skin/index.dart';

/// 经典桌面滚动框。包住一个列表或双轴视口即可，内容可完整显示时自动让出轨道。
///
/// 只装饰最近一层滚动位置。滑块、轨道定位和滚动活动仍由内核管理，不新建第二个视口。
/// [top]、[left] 可避开固定表头、行号等不参与滚动的区域。
/// [fixedTracks] 指定常驻的轨道。内容未溢出时保留灰色箭头，不响应定位和拖动。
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

  /// 100% 缩放下的标准轨道宽度。预留实际布局空间请用 [thicknessOf]。
  static const double thickness = 17;

  /// 与轨道、端点、滑块共用的整像素宽度，避免把半像素的剩余空间判成溢出。
  static double thicknessOf(BuildContext context) => _scaled(MediaQuery.devicePixelRatioOf(context));

  static double _scaled(double ratio) => (thickness * ratio).round() / ratio;

  @override
  State<WinScrollFrame> createState() => _FrameState();
}

class _Link {
  _Link(this.axis, this._frame);

  final Axis axis;
  final _FrameState _frame;
  core.ScrollState? state;
  AxisDirection? direction;
  Axis? mainAxis;
  bool visible = false;
  _Rail? _rail;

  /// 横纵主副轴互换时方向可能不变，但轨道仍须换绑。订阅跟随物理轴而非主轴。
  bool bind(core.ScrollState? next) {
    final previous = state;
    final nextDirection = next?.axisDirectionOf(axis);
    if (previous == next && direction == nextDirection && mainAxis == next?.axis) return false;
    if (previous != next) {
      if (previous != null && previous.mounted) {
        previous.dimensionsListenableOf(axis).removeListener(_check);
      }
      next?.dimensionsListenableOf(axis).addListener(_check);
    }
    _rail = null;
    state = next;
    direction = nextDirection;
    mainAxis = next?.axis;
    return true;
  }

  /// 撤掉某轴、移接或卸载不会再为此轨道送来合法的尺寸通知。
  void _check() {
    final current = state;
    if (current == null || !_frame.mounted) return;
    if (current.mounted && current.dimensionsListenableOf(axis).value != null) {
      final scope = current.context.getInheritedWidgetOfExactType<FrameScope>();
      if (scope != null && scope.owner == _frame.context && core.Scroll.maybeOf(current.context) == scope.outer) {
        return;
      }
    }
    bind(null);
    _frame._detached();
  }

  /// 客户区刷新不改变滚动位置时，保留两端按钮和拖动区域的整棵子树。
  /// 滚动、对比度、缩放和轨道尺寸分别由通知、继承依赖和布局约束更新。
  Widget rail(double step) {
    final previous = _rail;
    final key = ValueKey((state, direction, mainAxis));
    if (previous != null && previous.step == step && previous.key == key) return previous;
    return _rail = _Rail(key: key, link: this, step: step);
  }

  bool get attached => state?.mounted == true && state!.axisDirectionOf(axis) != null;
  double get overflow {
    final metrics = state?.dimensionsOf(axis);
    if (metrics == null || metrics.viewport <= 0) return 0;
    final range = metrics.max - metrics.min;
    return range.isFinite ? range : 0;
  }
}

class _FrameState extends State<WinScrollFrame> {
  late final _x = _Link(.horizontal, this), _y = _Link(.vertical, this);
  double _bar = WinScrollFrame.thickness;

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

  /// 两个方向共享同一份 State，分别跟踪轨道，换轴或反向后按新方向重建。
  bool _route(ScrollMetricsNotification n) {
    final state = FrameScope.source(context, n);
    if (state == null) return false;
    final link = n.metrics.axis == .vertical ? _y : _x;
    if (link.bind(state) && link.visible) setState(() {});
    _sync();
    return false;
  }

  void _detached() {
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == .persistentCallbacks) {
      binding.addPostFrameCallback((_) => _sync());
    } else {
      _sync();
    }
  }

  @override
  void didUpdateWidget(WinScrollFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fixedTracks != widget.fixedTracks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    }
  }

  @override
  void dispose() {
    _x.bind(null);
    _y.bind(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final v = widget.fixedTracks.contains(Axis.vertical) || _y.visible && _y.attached;
    final h = widget.fixedTracks.contains(Axis.horizontal) || _x.visible && _x.attached;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    _bar = WinScrollFrame._scaled(ratio);
    final track = _Track.track(skin);
    Widget region(Widget child) => MetaData(metaData: widget, behavior: HitTestBehavior.opaque, child: child);
    Widget rail(_Link link, Axis axis, double step) {
      if (link.visible && link.attached) {
        return region(link.rail(step));
      }
      return region(CustomPaint(painter: _Track(skin, ratio, axis, disabled: true)));
    }

    return core.Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: .only(right: v ? _bar : 0, bottom: h ? _bar : 0),
          child: FrameScope(
            owner: context,
            outer: core.Scroll.maybeOf(context),
            child: NotificationListener<ScrollMetricsNotification>(onNotification: _route, child: widget.child),
          ),
        ),
        if (v)
          core.Positioned(
            top: widget.top,
            bottom: h ? _bar : 0,
            right: 0,
            width: _bar,
            child: rail(_y, Axis.vertical, widget.verticalStep),
          ),
        if (h)
          core.Positioned(
            left: widget.left,
            right: v ? _bar : 0,
            bottom: 0,
            height: _bar,
            child: rail(_x, Axis.horizontal, widget.horizontalStep),
          ),
        if (v && h)
          core.Positioned(
            bottom: 0,
            right: 0,
            height: _bar,
            width: _bar,
            child: region(core.Div(style: .new(bgColor: track))),
          ),
      ],
    );
  }
}

class const _Rail({super.key, required final _Link link, required final double step}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // 客户区可在本帧先于轨道卸载。等框体重新计算占位，不再读取旧宿主。
    if (!link.attached) return const SizedBox.shrink();
    final skin = ControlSkin.of(context);
    final dark = skin.dark;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final state = link.state!;
    final axis = link.axis;
    final vertical = axis == Axis.vertical;
    return LayoutBuilder(
      builder: (context, limits) {
        final length = vertical ? limits.maxHeight : limits.maxWidth;
        final thickness = WinScrollFrame._scaled(ratio);
        final extent = math.min(thickness, length / 3.5);
        final rail = core.Scrollbar(
          alwaysVisible: true,
          radius: 0,
          thickness: thickness,
          mainAxisMargin: extent,
          minThumbLength: extent,
          thumbShape: _ThumbFace(vertical, ratio, extent, length),
          thumbColor: skin.contrast ? skin.ink : .new(dark ? 0xff4d4d4d : 0xffcdcdcd),
          hoverColor: skin.contrast ? skin.stroke : .new(dark ? 0xff7a7a7a : 0xffa6a6a6),
          trackHoverThumbColor: skin.contrast ? skin.ink : .new(dark ? 0xff4d4d4d : 0xffc0c0c0),
          dragColor: skin.contrast ? skin.ink : .new(dark ? 0xffa6a6a6 : 0xff606060),
        );
        final surface = CustomPaint(
          painter: _Track(skin, ratio, axis),
          child: core.Stack(
            fit: StackFit.expand,
            children: [
              rail.build(context, const SizedBox.expand(), state, axis),
              for (final first in [true, false])
                core.Positioned(
                  top: vertical && !first ? null : 0,
                  bottom: vertical && first ? null : 0,
                  left: !vertical && !first ? null : 0,
                  right: !vertical && first ? null : 0,
                  width: vertical ? null : extent,
                  height: vertical ? extent : null,
                  child: _StepButton(axis: axis, first: first, step: step, link: link),
                ),
            ],
          ),
        );
        if (vertical) return surface;
        // 鼠标位于横向条带或其端点时，垂直滚轮可直接横移。内核已处理的触控板、
        // Shift+滚轮不重复消费；到达边缘时把原始信号留给外层视口。
        return core.Div(
          event: .new(
            behavior: .translucent,
            onPointerSignal: (event) {
              final input = event.pointerEvent;
              if (input is! PointerScrollEvent || input.scrollDelta.dx != 0 || event.defaultPrevented) return;
              state.handlePointerSignal(axis, input, event, verticalAsHorizontal: true);
            },
          ),
          child: surface,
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
  final _phase = ValueNotifier(_StepPhase.normal);

  void _hover(bool over) {
    _over = over;
    _phase.value = !over
        ? .normal
        : _pointer == null
        ? .hot
        : .down;
  }

  void _step() {
    if (!widget.link.attached) return;
    final state = widget.link.state!;
    final axis = widget.axis;
    final metrics = state.dimensionsOf(axis);
    final direction = state.axisDirectionOf(axis);
    if (metrics == null || direction == null) return;
    final forward = widget.first == axisDirectionIsReversed(direction);
    final pixels = axis == .vertical ? state.offset2D.dy : state.offset2D.dx;
    final target = (pixels + (forward ? widget.step : -widget.step)).clamp(metrics.min, metrics.max);
    if (target == pixels) return;
    if (axis == .vertical) {
      state.scrollTo(y: target);
    } else {
      state.scrollTo(x: target);
    }
  }

  void _press(PointerDownEvent e) {
    if (_pointer != null || e.buttons != kPrimaryButton) return;
    _pointer = e.pointer;
    _hover(true);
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
    _pointer = null;
    _hover(e.kind == .mouse && e is PointerUpEvent && (Offset.zero & context.size!).contains(e.localPosition));
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vertical = widget.axis == Axis.vertical;
    final label = vertical ? (widget.first ? '向上滚动' : '向下滚动') : (widget.first ? '向左滚动' : '向右滚动');
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return core.Div(
      semantics: .new(label: label, button: true, onTap: _step),
      style: const .new(cursor: SystemMouseCursors.basic),
      event: .new(
        onPointerEnter: (_) => _hover(true),
        onPointerExit: (_) => _hover(false),
        onPointerDown: (e) => _press(e.pointerEvent as PointerDownEvent),
        onPointerUp: (e) => _stop(e.pointerEvent),
        onPointerCancel: _stop,
        onPointerSignal: (e) =>
            widget.link.state?.handlePointerSignal(widget.axis, e.pointerEvent as PointerSignalEvent, e),
      ),
      child: CustomPaint(painter: _Arrow(skin, ratio, widget.axis, widget.first, _phase)),
    );
  }
}

/// 只收窄可见表面。抓取、滚轮、定位和反向拖动仍由原轨道的整个矩形处理。
/// 长度和行程分别取整，避免中点处缩短一个像素或拖到底时留下缺口。
class _ThumbFace extends RoundedRectangleBorder {
  const _ThumbFace(this.vertical, this.ratio, this.cap, this.length);
  final bool vertical;
  final double ratio, cap, length;

  @override
  bool get preferPaintInterior => true;

  @override
  void paintInterior(Canvas canvas, Rect rect, Paint paint, {TextDirection? textDirection}) {
    final raw = vertical ? rect.height : rect.width;
    final range = length - cap * 2;
    final travel = range - raw;
    final fraction = travel < 1e-6 ? 0.0 : (((vertical ? rect.top : rect.left) - cap) / travel).clamp(0.0, 1.0);
    final pixels = (raw * ratio).round();
    final offset = ((cap * ratio).round() + ((range * ratio).round() - pixels) * fraction + 1e-7).round() / ratio;
    final edge = 1 / ratio;
    final face = vertical
        ? Rect.fromLTRB(rect.left + edge, offset, rect.right - edge, offset + pixels / ratio)
        : Rect.fromLTRB(offset, rect.top + edge, offset + pixels / ratio, rect.bottom - edge);
    canvas.drawRect(face, paint..isAntiAlias = false);
  }

  @override
  bool operator ==(Object other) =>
      other is _ThumbFace &&
      other.vertical == vertical &&
      other.ratio == ratio &&
      other.cap == cap &&
      other.length == length;

  @override
  int get hashCode => Object.hash(vertical, ratio, cap, length);
}

enum _StepPhase { normal, hot, down, disabled }

/// 禁用轨道没有交互节点，一次绘制轨道和两端箭头。浅色轨道靠正文一侧有一物理像素的分隔。
class _Track extends CustomPainter {
  const _Track(this.skin, this.ratio, this.axis, {this.disabled = false});
  final ControlSkin skin;
  final double ratio;
  final Axis axis;
  final bool disabled;

  static Color track(ControlSkin skin) => skin.contrast ? skin.paper : .new(skin.dark ? 0xff171717 : 0xfff0f0f0);

  @override
  void paint(Canvas canvas, Size size) {
    final vertical = axis == .vertical;
    final ink = Paint()
      ..isAntiAlias = false
      ..color = track(skin);
    canvas.drawRect(Offset.zero & size, ink);
    if (!skin.dark && !skin.contrast) {
      final edge = vertical ? Size(1 / ratio, size.height) : Size(size.width, 1 / ratio);
      canvas.drawRect(Offset.zero & edge, ink..color = skin.paper);
    }
    if (!disabled) return;
    final span = vertical ? size.height : size.width;
    final cap = math.min(WinScrollFrame._scaled(ratio), span / 2);
    final bounds = vertical ? Size(size.width, cap) : Size(cap, size.height);
    _Arrow.draw(canvas, bounds, skin, ratio, axis, true, .disabled);
    canvas.save();
    canvas.translate(vertical ? 0 : span - cap, vertical ? span - cap : 0);
    _Arrow.draw(canvas, bounds, skin, ratio, axis, false, .disabled);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Track old) =>
      old.skin != skin || old.ratio != ratio || old.axis != axis || old.disabled != disabled;
}

/// Win10 取三档折线字形而非缩放实心三角。每个方向每档只构造一次轮廓；
/// 指针悬停和按住直接使画笔失效，按钮和读屏节点不随指针重建。
class _Arrow extends CustomPainter {
  _Arrow(this.skin, this.ratio, this.axis, this.first, this.phase) : super(repaint: phase);
  final ControlSkin skin;
  final double ratio;
  final Axis axis;
  final bool first;
  final ValueNotifier<_StepPhase> phase;

  static final _glyphs = <(int, Axis, bool), Path>{};

  static Path _glyph(int half, Axis axis, bool first) {
    final weight = half == 5 ? 4.0 : 3.0;
    final path = Path();
    for (var i = 0; i <= half * 2; i++) {
      final d = (i - half).abs();
      final main = (first ? d : half - d).toDouble();
      final cross = i.toDouble();
      path.addRect(axis == .vertical ? .fromLTWH(cross, main, 1, weight) : .fromLTWH(main, cross, weight, 1));
    }
    return path;
  }

  static void draw(Canvas canvas, Size size, ControlSkin skin, double ratio, Axis axis, bool first, _StepPhase state) {
    final dark = skin.dark;
    final hot = state == .hot, down = state == .down;
    final ink = Paint()..isAntiAlias = false;
    final vertical = axis == .vertical;
    if (hot || down) {
      ink.color = skin.contrast
          ? skin.ink
          : down
          ? .new(dark ? 0xffa6a6a6 : 0xff606060)
          : .new(dark ? 0xff373737 : 0xffdadada);
      final edge = dark || skin.contrast ? 0.0 : 1 / ratio;
      canvas.drawRect(.fromLTRB(vertical ? edge : 0, vertical ? 0 : edge, size.width, size.height), ink);
    }
    ink.color = skin.contrast
        ? (hot || down
              ? skin.paper
              : state == .disabled
              ? skin.muted
              : skin.ink)
        : switch (state) {
            .disabled => const .new(0xffbfbfbf),
            .down => .new(dark ? 0xff171717 : 0xffffffff),
            .hot => .new(dark ? 0xff676767 : 0xff000000),
            .normal => .new(dark ? 0xff676767 : 0xff606060),
          };
    final half = ratio >= 1.5
        ? 5
        : ratio >= 1.25
        ? 4
        : 3;
    final w = (size.width * ratio).round(), h = (size.height * ratio).round();
    final x = w ~/ 2 - half + (!vertical && !first && half != 5 ? 1 : 0);
    final y =
        h ~/ 2 -
        half +
        (vertical
            ? first && half == 5
                  ? 2
                  : 1
            : 0);
    final glyph = _glyphs[(half, axis, first)] ??= _glyph(half, axis, first);
    canvas.save();
    if (x < 0 || y < 0 || math.min(w, h) < half * 2 + 2) canvas.clipRect(Offset.zero & size);
    canvas.scale(1 / ratio);
    canvas.translate(x.toDouble(), y.toDouble());
    canvas.drawPath(glyph, ink);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, skin, ratio, axis, first, phase.value);

  @override
  bool shouldRepaint(_Arrow old) =>
      old.skin != skin || old.ratio != ratio || old.axis != axis || old.first != first || old.phase != phase;
}
