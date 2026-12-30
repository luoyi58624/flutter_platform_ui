import 'package:android_ui/src/core.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 进度条。动画和边界处理复用 [Progress]，默认使用主色。
class AndroidProgress extends StatelessWidget {
  const AndroidProgress({
    super.key,
    this.value,
    this.max = 100,
    this.buffer,
    this.color,
    this.trackColor,
    this.style,
    this.duration = const .new(milliseconds: 200),
    this.semanticLabel,
    this.contentBuilder,
  }) : shape = .line,
       strokeWidth = null;

  /// 完成量，null 表示不确定进度。
  final double? value;
  final double max;
  final double? buffer;
  final Color? color;
  final Color? trackColor;
  final Style? style;
  final Duration duration;
  final String? semanticLabel;

  /// 尾部或圆心内容，接收基础组件归一化后的进度。
  final Widget Function(BuildContext context, ProgressValue value)? contentBuilder;
  final ProgressShape shape;
  final double? strokeWidth;

  /// 环形进度，默认直径 40。
  const AndroidProgress.circle({
    super.key,
    this.value,
    this.max = 100,
    this.buffer,
    this.color,
    this.trackColor,
    this.style,
    this.duration = const .new(milliseconds: 200),
    this.semanticLabel,
    this.contentBuilder,
    this.strokeWidth = 4,
  }) : shape = .circle,
       assert(strokeWidth == null || strokeWidth > 0 && strokeWidth < double.infinity);

  @override
  Widget build(BuildContext context) => _buildM2(context);
}
