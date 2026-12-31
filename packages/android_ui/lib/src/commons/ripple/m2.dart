part of 'index.dart';

/// 短按也完成扩散，长按保持到释放。
final class _M2Wave extends _Wave {
  _M2Wave(super.source, Offset delta, double opacity, super.color, super.waves)
    : fadeIn = Animation(
        keyframes: {
          0: const .new(opacity: 0),
          100: .new(opacity: opacity),
        },
        animationDuration: const .new(milliseconds: 100),
        animationFillMode: .forwards,
        animationTimingFunction: _curve,
      ),
      expansion = Animation(
        keyframes: {
          0: .new(transform: .matrix(.3, 0, 0, .3, delta.dx, delta.dy)),
          100: const .new(transform: .scale(1)),
        },
        animationDuration: _duration,
        animationFillMode: .forwards,
        animationTimingFunction: _curve,
      ) {
    _timer = Timer(_duration, () {
      if (_released) _fade(false);
    });
  }

  static const _curve = Cubic(0, 0, .2, 1);
  static const _duration = Duration(milliseconds: 250);
  final Animation fadeIn, expansion;
  late Timer _timer;
  bool _released = false;
  Duration? _exit;

  @override
  void release({bool cancel = false}) {
    if (_released) return;
    _released = true;
    if (cancel || !_timer.isActive) _fade(cancel);
  }

  void _fade(bool cancel) {
    _timer.cancel();
    _exit = Duration(milliseconds: cancel ? 75 : 300);
    waves.value = [...waves.value];
    _timer = Timer(_exit!, finish);
  }

  @override
  void dispose() => _timer.cancel();

  /// 动画由 Div 执行。扩散、淡入和退出各自保留进度。
  @override
  Widget paint(double r, Color tint, Size? bounds) => Div(
    style: .new(
      width: r * 2,
      height: r * 2,
      opacity: _exit == null ? 1 : 0,
      transition: [.field(.opacity, _exit ?? const .new(milliseconds: 300), _curve)],
      animation: [expansion],
    ),
    child: Div(
      style: .new(width: r * 2, height: r * 2, borderRadius: .circular(r), bgColor: tint, animation: [fadeIn]),
    ),
  );
}
