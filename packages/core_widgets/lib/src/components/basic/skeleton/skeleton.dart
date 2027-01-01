import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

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

/// 加载时展示占位骨架，保留正文状态。
class const Skeleton({
  super.key,

  /// 是否显示骨架。
  final bool loading = true,

  /// 正文行数，有限值向下取整后限制在 1 到 10，取整为 0 或 NaN 时使用 3 行。
  final num rows = 3,

  /// 是否显示边长为 42 的头像占位。
  final bool avatar = false,

  /// 占位图形填充色，未指定时使用中性的半透明色。
  final Color? color,

  /// 应用到根视图的样式。
  final Style? style,

  /// 加载结束后展示的正文，加载期间保留实例并暂停焦点、语义和动画。
  final Widget? child,
}) extends StatelessWidget {
  int get _rowCount {
    if (rows.isNaN) return 3;
    if (rows == double.infinity) return 10;
    if (rows == double.negativeInfinity) return 1;
    final count = rows.floor();
    return (count == 0 ? 3 : count).clamp(1, 10);
  }

  @override
  Widget build(BuildContext context) {
    return Div(
      style: style,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (loading) Builder(builder: _buildPlaceholder),
          if (child != null) Visibility(visible: !loading, maintainState: true, child: child!),
        ],
      ),
    );
  }

  /// 在根 Div 内订阅背景色，让局部变量只刷新占位部分。
  Widget _buildPlaceholder(BuildContext context) {
    final fill = color ?? Color(ThemeModeProvider.isDark(context) ? 0x22ffffff : 0x15000000);
    final count = _rowCount;
    Widget block(Object width, double height, [double radius = 6]) => Div(
      style: .new(width: width, height: height, bgColor: fill, borderRadius: .circular(radius)),
    );

    return Div(
      style: _pulseStyle,
      child: Row(
        crossAxisAlignment: .start,
        spacing: 14,
        children: [
          if (avatar) block(42, 42, 999),
          Expanded(
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                block('42%', 18),
                for (var i = 0; i < count; i++) ...[
                  SizedBox(height: i == 0 ? 18 : 12),
                  block(i == count - 1 ? '66%' : '100%', 13),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
