part of 'index.dart';

/// 还原 ElDialog 的三条曲线，用固定的 24 个逻辑像素代替原来的自身高度 10%。
abstract final class _ElementDialog {
  static const Duration _duration = .new(milliseconds: 250);

  static Future<void> show(BuildContext context) => _DialogDemo.show(
    context,
    contentBuilder: _ElementDialogContent.new,
    scrim: const .new(0x8a000000),
    reverse: true,
    enter: const .new(
      opacity: 1,
      transform: .translateY(0),
      starting: .new(opacity: 0, transform: .translateY(-24)),
      transition: [
        .field(.opacity, _duration, Curves.linear),
        .field(.transform, _duration, Curves.easeOut),
        .field(.bgColor, _duration, Curves.decelerate),
      ],
    ),
  );
}
