part of '../index.dart';

/// 已解析的闪烁节奏，字段全部填满。
typedef _ResolvedBlink = ({bool enabled, Duration on, Duration off, Duration resume, Duration fade, Curve fadeCurve});

/// 已解析的光标样式，字段全部填满；记录按值比较，值相等的声明不会触发重绘。
typedef _ResolvedCaret = ({
  bool visible,
  Color color,
  double width,
  double? height,
  double radius,
  Offset offset,
  bool showInSelection,
  _ResolvedBlink blink,
  bool animatePlacement,
  Duration motionDuration,
  Curve motionCurve,
  Duration motionDelay,
});

/// 组件缺省值之外仍未声明的字段，取与旧实现一致的值。
const _defaultCaretWidth = 1.5;
const _defaultBlinkOn = Duration(milliseconds: 500);
const _defaultBlinkOff = Duration(milliseconds: 500);
const _defaultBlinkResume = Duration(milliseconds: 500);
const _defaultCaretMotion = Duration(milliseconds: 80);

// Duration 在常量构造函数里无法断言，取值时再校验：亮灭时长必须为正，其余负值按 0 处理。
Duration _phase(Duration? value, Duration fallback, String name) {
  if (value == null) return fallback;
  assert(value > Duration.zero, 'ElCaretBlink.$name 必须大于 0');
  return value > Duration.zero ? value : const Duration(milliseconds: 1);
}

Duration _nonNegative(Duration? value, Duration fallback) {
  final result = value ?? fallback;
  return result < Duration.zero ? Duration.zero : result;
}

_ResolvedCaret _resolveCaretStyle(ElCaretStyle style, Color fallbackColor, ElTransition? transition) {
  final blink = style.blink;
  return (
    visible: style.visible ?? true,
    color: style.color ?? fallbackColor,
    width: style.width ?? _defaultCaretWidth,
    height: style.height,
    radius: style.radius ?? 0,
    offset: style.offset ?? Offset.zero,
    showInSelection: style.showInSelection ?? true,
    blink: (
      enabled: blink?.enabled ?? true,
      on: _phase(blink?.onDuration, _defaultBlinkOn, 'onDuration'),
      off: _phase(blink?.offDuration, _defaultBlinkOff, 'offDuration'),
      resume: _nonNegative(blink?.resumeDelay, _defaultBlinkResume),
      fade: _nonNegative(blink?.fadeDuration, Duration.zero),
      fadeCurve: blink?.fadeCurve ?? Curves.linear,
    ),
    animatePlacement: transition != null,
    motionDuration: _nonNegative(style.motionDuration, transition?.duration ?? _defaultCaretMotion),
    motionCurve: style.motionCurve ?? transition?.curve ?? Curves.ease,
    motionDelay: style.motionDuration == null ? _nonNegative(transition?.delay, Duration.zero) : Duration.zero,
  );
}

/// 光标闪烁：一个 Timer 推进亮灭阶段，渐变时另用一个 AnimationController。
///
/// 只对外提供不透明度，阶段之间没有动画帧；硬切换时整个保持期都不占用 ticker。
/// 是否该计时由编辑器判断（焦点、可见、选区、TickerMode、应用前后台），这里只负责节奏。
class _CaretBlink {
  _CaretBlink({required this.vsync, required this.hold});

  final TickerProvider vsync;

  /// 返回 true 时到点也不熄灭，保持常亮并在一个亮起时长后再检查，例如拖动光标水滴期间。
  final bool Function() hold;

  final ValueNotifier<double> _opacity = ValueNotifier(1);
  _ResolvedBlink _config = (
    enabled: true,
    on: _defaultBlinkOn,
    off: _defaultBlinkOff,
    resume: _defaultBlinkResume,
    fade: Duration.zero,
    fadeCurve: Curves.linear,
  );
  Timer? _timer;
  AnimationController? _fade;
  bool _on = true;

  /// 当前不透明度，0 到 1。
  ValueListenable<double> get opacity => _opacity;

  /// 是否正在计时。
  bool get active => _timer != null;

  /// 更新节奏，返回是否变化；变化后由调用方决定是否重新开始。
  bool configure(_ResolvedBlink config) {
    if (config == _config) return false;
    _config = config;
    return true;
  }

  /// 立即亮起；[run] 为 true 时保持 resumeDelay 后开始闪烁。
  void restart({required bool run}) {
    _cancel();
    _on = true;
    _show(1, animate: false);
    if (run) _schedule(_config.resume);
  }

  /// 计时状态与 [run] 不一致时开始或停止；一致时保持当前相位。
  void update({required bool run}) {
    if (run == active) return;
    if (run) {
      restart(run: true);
    } else {
      stop();
    }
  }

  /// 停止计时并保持常亮。
  void stop() => restart(run: false);

  void _schedule(Duration duration) => _timer = Timer(duration, _advance);

  void _advance() {
    _timer = null;
    if (hold()) {
      _on = true;
      _show(1, animate: false);
      _schedule(_config.on);
      return;
    }
    _on = !_on;
    final phase = _on ? _config.on : _config.off;
    _show(_on ? 1 : 0, animate: true, within: phase);
    _schedule(phase);
  }

  void _show(double target, {required bool animate, Duration within = Duration.zero}) {
    final fade = within < _config.fade ? within : _config.fade;
    if (!animate || fade <= Duration.zero) {
      _fade?.stop();
      _opacity.value = target;
      return;
    }
    final controller = _fade ??= AnimationController(vsync: vsync)..addListener(() => _opacity.value = _fade!.value);
    controller
      ..value = _opacity.value
      ..animateTo(target, duration: fade, curve: _config.fadeCurve);
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _cancel();
    _fade?.dispose();
    _opacity.dispose();
  }
}
