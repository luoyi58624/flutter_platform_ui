part of 'index.dart';

/// 还原 ElDialog 的三条曲线，用固定的 24 个逻辑像素代替原来的自身高度 10%。
abstract final class _ElementDialog {
  static const Duration _duration = .new(milliseconds: 250);
  static const Transform _offset = .translateY(-24);

  static Future<void> show(BuildContext context) => _DialogDemo.show(
    context,
    title: 'Element Dialog',
    hint: '面板从上方 24 像素处滑入，关闭时沿原路返回。留意遮罩，它会比面板晚一些变淡。',
    scrim: const .new(0x8a000000),
    enter: const .new(
      opacity: 1,
      transform: .translateY(0),
      starting: .new(opacity: 0, transform: _offset),
      transition: [
        .field(.opacity, _duration, Curves.linear),
        .field(.transform, _duration, Curves.easeOut),
        .field(.bgColor, _duration, Curves.decelerate),
      ],
    ),
    exit: _exit,
  );

  /// 透明度就是旧版控制器的线性进度。中途关闭只倒放走过的时间和曲线。
  static Style _exit(ResolvedBox frame) {
    final progress = frame.opacity!;
    final duration = _duration * progress;
    Curve reverse(Curve curve) => progress == 1 ? curve.flipped : _ReverseSegment(curve, progress);
    return .new(
      opacity: 0,
      transform: _offset,
      transition: [
        .field(.opacity, duration, Curves.linear),
        .field(.transform, duration, reverse(Curves.easeOut)),
        .field(.bgColor, duration, reverse(Curves.decelerate)),
      ],
    );
  }
}

/// 将入场曲线已走过的 [0, progress] 段反向归一化，避免半途关闭时跳到完整曲线。
class _ReverseSegment extends Curve {
  _ReverseSegment(this.curve, this.progress) : _end = curve.transform(progress);

  final Curve curve;
  final double progress;
  final double _end;

  @override
  double transformInternal(double t) => _end == 0 ? t : 1 - curve.transform(progress * (1 - t)) / _end;
}
