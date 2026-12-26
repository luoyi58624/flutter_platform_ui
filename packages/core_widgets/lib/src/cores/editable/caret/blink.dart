import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../flutter_widgets.dart';

/// 已解析的闪烁节奏，字段全部填满。
typedef ResolvedBlink = ({bool enabled, Duration on, Duration off, Duration resume, Duration fade, Curve fadeCurve});

/// 光标闪烁：一个 Timer 推进亮灭阶段，渐变时另用一个 AnimationController。
///
/// 只对外提供不透明度，阶段之间没有动画帧；硬切换时整个保持期都不占用 ticker。
/// 是否该计时由编辑器判断（焦点、可见、选区、TickerMode、应用前后台），这里只负责节奏。
final class CaretBlinkController {
  CaretBlinkController({required this.vsync, required this.hold});

  /// 未指定闪烁样式时的节奏。
  static const ResolvedBlink defaults = (
    enabled: true,
    on: Duration(milliseconds: 500),
    off: Duration(milliseconds: 500),
    resume: Duration(milliseconds: 500),
    fade: Duration.zero,
    fadeCurve: Curves.linear,
  );

  final TickerProvider vsync;

  /// 返回 true 时到点也不熄灭，保持常亮并在一个亮起时长后再检查，例如拖动光标水滴期间。
  final bool Function() hold;

  final ValueNotifier<double> _opacity = ValueNotifier(1);
  ResolvedBlink _config = defaults;
  Timer? _timer;
  AnimationController? _fade;
  bool _on = true;

  /// 当前不透明度，0 到 1。
  ValueListenable<double> get opacity => _opacity;

  /// 是否正在计时。
  bool get active => _timer != null;

  /// 更新节奏，返回是否变化；变化后由调用方决定是否重新开始。
  bool configure(ResolvedBlink config) {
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
