part of 'skeleton.dart';

const _pulseStyle = Style(
  padding: .symmetric(vertical: 12),
  animation: [
    .new(
      animationDuration: .new(milliseconds: 1500),
      animationTimingFunction: Curves.easeInOut,
      animationIterationCount: double.infinity,
      keyframes: {0: .new(opacity: 1), 50: .new(opacity: .45), 100: .new(opacity: 1)},
    ),
  ],
);

extension _SkeletonStyle on Skeleton {
  Color _fillColor(BuildContext context) =>
      color ?? (ThemeModeProvider.isDark(context) ? const .new(0x22ffffff) : const .new(0x15000000));

  Style _blockStyle(Color fill, Object width, double height, double? radius) =>
      .new(width: width, height: height, bgColor: fill, borderRadius: .circular(radius ?? 6));
}
