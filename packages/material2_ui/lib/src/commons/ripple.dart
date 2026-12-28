import 'dart:async';
import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:flutter/rendering.dart' show BoxParentData;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;

const _rippleCurve = Cubic(0, 0, .2, 1);

/// 同一种按压在已有悬停或焦点底色上，达到相同峰值所需的波纹强度。
typedef M2WaveOpacity = ({double idle, double hover, double focus});

/// 需要保护前景时，指定底层波纹的颜色。仅修改绘制层级，不替换内容或重启按压波纹。
class M2RippleFace extends Positioned {
  const M2RippleFace({super.key, this.waveColor, this.waveOpacity, this.minTapHeight, required super.child})
    : super.relative(zIndex: waveColor == null ? 0 : 1);

  final Color? waveColor;

  /// 按下时只取一次，移出、松开及淡出期间不因当前状态变化而重启动画。
  final M2WaveOpacity? waveOpacity;

  /// 非空时，由同一个基础按钮接收完整操作，内层只负责绘制。
  final double? minTapHeight;
}

/// 将热区收到的按压事件转发给独立视觉盒，不创建第二个点击或键盘动作。
/// 一个控制器只连接一个波纹宿主；由创建者在不再使用时释放。
class M2RippleController {
  _RippleState? _state;
  bool _disposed = false;

  /// 热区先处理原回调，再把未取消的按下事件转发到卡面。
  void down(TapEventDetails event) => _state?._down(event);

  /// 结束同一指针或按键创建的波纹。
  void up(TapEventDetails event) => _state?._up(event);

  /// 取消当前指针；null 表示键盘失焦。
  void cancel(PointerEvent? event) => _state?._cancel(event);

  /// 断开宿主，释放后不再连接新的波纹。
  void dispose() {
    _disposed = true;
    _state = null;
  }

  void _attach(_RippleState state) {
    assert(!_disposed, '不能复用已释放的 M2RippleController');
    assert(_state == null || identical(_state, state), '一个控制器只能连接一个波纹宿主');
    if (!_disposed) _state = state;
  }

  void _detach(_RippleState state) {
    if (identical(_state, state)) _state = null;
  }
}

/// 为已配置的视图附加波纹反馈，实现及运行时状态保持私有。
extension M2RippleExt on Div {
  /// 保留视图的基础配置，在内容上方叠加波纹；不额外添加点击动作或按钮语义。
  ///
  /// 指针反馈默认从按下位置扩散，[center] 为 true 时从中心触发，键盘反馈始终从中心触发。
  /// [radius] 固定普通波纹的扩散半径，不改变宿主布局或点击热区。
  /// [color] 省略时跟随 `Div.of(context).currentColor`，峰值透明度由 [opacity] 控制。
  /// 默认每圈波纹保留按下时的颜色；开启 [followColor] 后，播放中的波纹也会实时跟色。
  /// 禁用时不再创建波纹，已有波纹正常扩散并淡出。
  /// [clipBehavior] 默认沿宿主圆角或路径硬裁剪，设为 `.none` 可允许越界。
  /// 宿主样式显式指定的裁剪方式优先。
  /// [indicator] 指定选择标记，点击文字也只在标记中心绘制圆形波纹。
  /// [follow] 将波纹中心绑定到移动的滑块，扩散和淡出时持续跟随。
  /// [followSpread] 在跟随目标短边半径上增加的距离；省略时使用固定半径 20。
  /// [controller] 指定时不监听本节点按压，由外部热区转发事件，视觉仍沿本节点边界裁剪。
  Widget withRipple({
    Color? color,
    bool followColor = false,
    bool center = false,
    double? radius,
    double opacity = .25,
    Clip clipBehavior = .hardEdge,
    GlobalKey? indicator,
    LayerLink? follow,
    double? followSpread,
    M2RippleController? controller,
  }) => _Ripple(
    key: key == null ? null : ValueKey(key),
    view: this,
    color: color,
    followColor: followColor,
    center: center,
    radius: radius,
    opacity: opacity,
    style: style?.clipBehavior != null ? style! : Style(clipBehavior: clipBehavior).merge(style),
    indicator: indicator,
    follow: follow,
    followSpread: followSpread,
    controller: controller,
  );
}

class _Ripple extends StatefulWidget {
  const _Ripple({
    super.key,
    required this.view,
    this.color,
    required this.followColor,
    required this.center,
    this.radius,
    required this.opacity,
    required this.style,
    this.indicator,
    this.follow,
    this.followSpread,
    this.controller,
  }) : assert(opacity >= 0 && opacity <= 1),
       assert(radius == null || (radius > 0 && radius < double.infinity)),
       assert(followSpread == null || (follow != null && followSpread >= 0 && followSpread < double.infinity));

  final Div view;
  final GlobalKey? indicator;
  final LayerLink? follow;
  final double? followSpread;
  final M2RippleController? controller;
  final Color? color;
  final bool followColor;
  final bool center;
  final double? radius;
  final double opacity;
  final Style style;

  @override
  State<_Ripple> createState() => _RippleState();
}

class _RippleState extends State<_Ripple> {
  final _surfaceKey = GlobalKey();
  final _waves = <_RippleWave>[];
  // 多指或键盘与触摸同时按下时，每次释放只结束对应的波纹。
  final _presses = <Object, _RippleWave>{};

  bool get _inactive => widget.view.disabled || widget.view.semantics?.properties.enabled == false;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(_Ripple oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    // 停用后可能收不到抬起事件，按正常释放处理，不截断已启动的波纹。
    if (_inactive) {
      for (final wave in _presses.values) {
        _finish(wave);
      }
      _presses.clear();
    }
  }

  _RippleWave? _start(Offset? globalPosition) {
    if (_inactive) return null;
    if (widget.follow case final link?) {
      final size = link.leaderSize;
      final spread = widget.followSpread;
      final radius = size == null || spread == null ? 20.0 : size.shortestSide / 2 + spread;
      return _expand(Offset.zero, Offset.zero, radius);
    }
    final surface = _surfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (surface == null || !surface.hasSize) return null;
    if (widget.indicator case final key?) {
      final marker = key.currentContext?.findRenderObject() as RenderBox?;
      if (marker == null || !marker.hasSize) return null;
      final center = marker.localToGlobal(marker.size.center(Offset.zero), ancestor: surface);
      return _expand(center, center, math.max(20, marker.size.shortestSide / 2));
    }
    final rect = _RippleLayout.bounds(surface);
    if (rect == null || rect.isEmpty) return null;
    final position = widget.center || globalPosition == null ? rect.center : surface.globalToLocal(globalPosition);
    return _expand(position, rect.center, widget.radius ?? (rect.bottomRight - rect.topLeft).distance / 2);
  }

  _RippleWave _expand(Offset position, Offset target, double radius) {
    late final host = Div.of(_surfaceKey.currentContext!);
    final color = widget.followColor ? null : widget.color ?? host.currentColor;
    var opacity = widget.opacity;
    if (widget.view.child case M2RippleFace(waveOpacity: final levels?)) {
      opacity = host.hasFocusVisible ? levels.focus : (host.hasHover ? levels.hover : levels.idle);
    }
    final wave = _RippleWave(position, target, radius, opacity, color);
    setState(() => _waves.add(wave));
    // 短按也保留完整扩散；长按到期后继续保持，直到释放才淡出。
    wave.hold = Timer(const Duration(milliseconds: 250), () {
      wave.ready = true;
      if (wave.released) _fade(wave);
    });
    return wave;
  }

  void _finish(_RippleWave? wave, {bool canceled = false}) {
    if (wave == null || !_waves.contains(wave)) return;
    wave.released = true;
    if (canceled || wave.ready) _fade(wave, canceled: canceled);
  }

  void _fade(_RippleWave wave, {bool canceled = false}) {
    if (!mounted || wave.fading || !_waves.contains(wave)) return;
    wave.hold?.cancel();
    wave.fadeDuration = Duration(milliseconds: canceled ? 75 : 300);
    setState(() => wave.fading = true);
    wave.removal = Timer(wave.fadeDuration, () {
      if (mounted) setState(() => _waves.remove(wave));
    });
  }

  void _down(TapEventDetails event) {
    widget.view.event?.onTapDown?.call(event);
    if (event.defaultPrevented) return;
    final source = event.keyEvent?.physicalKey ?? event.pointer;
    _finish(_presses.remove(source), canceled: true);
    final wave = _start(event.pointerEvent == null ? null : event.globalPosition);
    if (wave != null) _presses[source] = wave;
  }

  void _up(TapEventDetails event) {
    widget.view.event?.onTapUp?.call(event);
    _finish(_presses.remove(event.keyEvent?.physicalKey ?? event.pointer));
  }

  void _cancel(PointerEvent? event) {
    widget.view.event?.onTapCancel?.call(event);
    if (event != null) {
      _finish(_presses.remove(event.pointer), canceled: true);
      return;
    }
    // 键盘失焦时没有指针输入，不能把尚未松开的触摸波纹一起移除。
    for (final key in _presses.keys.whereType<PhysicalKeyboardKey>().toList()) {
      _finish(_presses.remove(key), canceled: true);
    }
  }

  void _clear() {
    for (final wave in _waves) {
      wave.hold?.cancel();
      wave.removal?.cancel();
    }
    _waves.clear();
    _presses.clear();
  }

  @override
  void reassemble() {
    super.reassemble();
    // 热重载保留 State，但旧的按压序列可能已经中断。
    _clear();
  }

  @override
  void deactivate() {
    _clear();
    super.deactivate();
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 子类在构造时已配置好事件和语义。只装饰按压阶段，点击、按键和读屏动作原样保留。
    final view = widget.view;
    final event = widget.controller == null
        ? (view.event ?? const Event()).copyWith(onTapDown: _down, onTapUp: _up, onTapCancel: _cancel)
        : view.event;
    final content = Builder(
      builder: (context) {
        return Stack(
          key: _surfaceKey,
          fit: .passthrough,
          // 这里是内容盒，不是波纹的裁剪边界。否则大于图标的圆会被截成矩形，
          // 跟随开关滑块的波纹也会被裁掉。仅由外层宿主按自身圆角或路径裁剪。
          clipBehavior: .none,
          children: [
            view.child is Widget ? view.child as Widget : Div(child: view.child),
            if (_waves.isNotEmpty && widget.indicator == null && widget.follow == null && widget.radius == null)
              Positioned.fill(
                child: Flow(
                  clipBehavior: Clip.none,
                  delegate: _RippleLayout(_surfaceKey),
                  children: [for (final wave in _waves) _buildWave(context, wave)],
                ),
              )
            else
              for (final wave in _waves)
                Positioned(
                  key: ObjectKey(wave),
                  left: wave.target.dx - wave.radius,
                  top: wave.target.dy - wave.radius,
                  child: _buildWave(context, wave),
                ),
          ],
        );
      },
    );
    // 波纹只装饰内容和按压事件；按钮仍由基础 Button 布局并生成键盘和读屏动作。
    if (view is Button) {
      final height = switch (view.child) {
        M2RippleFace(:final minTapHeight) => minTapHeight,
        _ => null,
      };
      return Button(
        key: view.key,
        style: height == null
            ? widget.style
            : .new(
                minHeight: height,
                cursor: widget.style.cursor,
                userSelect: widget.style.userSelect,
                onDisabled: .new(cursor: widget.style.onDisabled?.cursor),
              ),
        event: event,
        disabled: view.disabled,
        // 分离热区时内层已有 block 的默认宽度，外层再次铺满会吃掉显式宽度以外的点击。
        block: height == null && view.block,
        expanded: view.expanded,
        autofocus: view.autofocus,
        focusNode: view.focusNode,
        semanticLabel: view.semanticLabel,
        child: height == null
            ? content
            : Builder(
                builder: (context) {
                  final host = Div.of(context);
                  final style = widget.style;
                  // 交互只由外层 Button 接收。保留内层 onFocusVisible 会凭空多出一个 Tab 停靠点。
                  return Div(
                    disabled: view.disabled,
                    style: style
                        .copyWith(onHover: null, onFocus: null, onFocusVisible: null, onTap: null)
                        .merge(host.hasHover ? style.onHover : null)
                        .merge(host.hasFocus ? style.onFocus : null)
                        .merge(host.hasFocusVisible ? style.onFocusVisible : null)
                        .merge(host.hasTap ? style.onTap : null),
                    child: content,
                  );
                },
              ),
      );
    }
    if (view is Card) {
      return Card(
        key: view.key,
        style: widget.style,
        event: event,
        autofocus: view.autofocus,
        focusNode: view.focusNode,
        semanticLabel: view.semanticLabel,
        disabled: view.semantics.properties.enabled == null ? null : view.disabled,
        selected: view.semantics.properties.selected,
        child: content,
      );
    }
    return Div(
      key: view.key,
      disabled: view.disabled,
      selected: view.selected,
      focusNode: view.focusNode,
      autofocus: view.autofocus,
      semantics: view.semantics,
      style: widget.style,
      event: event,
      child: content,
    );
  }

  Widget _buildWave(BuildContext context, _RippleWave wave) {
    final face = widget.view.child;
    final tint = face is M2RippleFace ? face.waveColor : null;
    final view = IgnorePointer(
      key: ObjectKey(wave),
      child: Div(
        style: .new(
          width: wave.radius * 2,
          height: wave.radius * 2,
          opacity: wave.fading ? 0 : 1,
          transition: [.field(.opacity, wave.fadeDuration, _rippleCurve)],
          animation: [wave.expansion],
        ),
        // 将淡入与退出分层，释放时保留正在进行的扩散和淡入时间线。
        child: Div(
          style: .new(
            width: wave.radius * 2,
            height: wave.radius * 2,
            borderRadius: .circular(wave.radius),
            bgColor: tint ?? wave.color ?? widget.color ?? Div.of(context).currentColor,
            animation: [wave.fadeIn],
          ),
        ),
      ),
    );
    final link = widget.follow;
    if (link == null) return view;
    return CompositedTransformFollower(
      link: link,
      showWhenUnlinked: false,
      targetAnchor: Alignment.center,
      followerAnchor: Alignment.center,
      child: view,
    );
  }
}

/// 标签勾选会改变宽度和内边距。绘制时按当前视觉盒定位，保留每圈波纹的动画进度。
class _RippleLayout extends FlowDelegate {
  const _RippleLayout(this.surfaceKey);
  final GlobalKey surfaceKey;

  static Rect? bounds(RenderBox surface) {
    // 排除外边距，沿内容和语义宿主累加偏移，避免重复应用视图自身的变换。
    RenderObject? host = surface;
    var offset = Offset.zero;
    while (host != null && host is! RenderDiv) {
      if (host.parentData case BoxParentData(offset: final childOffset)) offset += childOffset;
      host = host.parent;
    }
    return host is RenderDiv && host.hasSize ? host.selfHitRect.shift(-offset) : null;
  }

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) => const BoxConstraints();

  @override
  void paintChildren(FlowPaintingContext context) {
    final surface = surfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (surface == null) return;
    final rect = bounds(surface);
    if (rect == null || rect.isEmpty) return;
    final diameter = (rect.bottomRight - rect.topLeft).distance;
    final origin = rect.center - Offset(diameter / 2, diameter / 2);
    for (var i = 0; i < context.childCount; i++) {
      final scale = diameter / context.getChildSize(i)!.width;
      context.paintChild(
        i,
        transform: Matrix4.translationValues(origin.dx, origin.dy, 0)..scaleByDouble(scale, scale, 1, 1),
      );
    }
  }

  @override
  bool shouldRepaint(_RippleLayout oldDelegate) => true;
}

class _RippleWave {
  _RippleWave(Offset position, this.target, this.radius, double opacity, this.color)
    : fadeIn = Animation(
        keyframes: {
          0: const Style(opacity: 0),
          100: Style(opacity: opacity),
        },
        animationDuration: const Duration(milliseconds: 100),
        animationFillMode: .forwards,
        animationTimingFunction: _rippleCurve,
      ),
      expansion = Animation(
        keyframes: {
          0: Style(transform: Transform.matrix(.3, 0, 0, .3, position.dx - target.dx, position.dy - target.dy)),
          100: const Style(transform: Transform.scale(1)),
        },
        animationDuration: const Duration(milliseconds: 250),
        animationFillMode: .forwards,
        animationTimingFunction: _rippleCurve,
      );
  final Offset target;
  final Color? color;
  final double radius;
  final Animation fadeIn;
  final Animation expansion;
  Timer? hold;
  Timer? removal;
  bool ready = false;
  bool released = false;
  bool fading = false;
  Duration fadeDuration = const Duration(milliseconds: 300);
}
