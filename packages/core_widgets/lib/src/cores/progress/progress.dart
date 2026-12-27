import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/widgets.dart' as flutter show Align, ConstrainedBox;

import '../../../flutter_widgets.dart';
import '../../styles/style/style.dart' show Border, Style;
import '../div/index.dart' show Div, DivBorderPainter;
import '../stack/index.dart' show Positioned, Stack;

part 'painter.dart';
part 'state.dart';

/// 进度展示方式。
enum ProgressShape {
  /// 条形。
  line,

  /// 环形。
  circle,
}

/// 条形不确定进度的运动方式。
enum ProgressMotion {
  /// 两段色条依次加速伸展、收缩。
  sweep,

  /// 三成宽的色块在槽内来回往返。
  bounce,
}

/// 自定义内容收到的归一化进度值。
@immutable
class ProgressValue {
  /// 创建包含完成量、总量和百分比的读数值。
  const ProgressValue({required this.value, required this.max, required this.percentage});

  /// 合法完成量，不确定时为 `null`。
  final double? value;

  /// 合法总量。
  final double max;

  /// 0 到 100 的完成百分比，不确定时为 0。
  final double percentage;
}

/// 只负责绘制进度、缓冲层及过渡动画的视图，配色由调用方提供。
class Progress extends StatefulWidget {
  /// 创建条形进度，省略 [value] 时显示不确定进度。
  const Progress({
    super.key,
    required this.color,
    this.trackColor = const Color(0x00000000),
    this.bufferColor = const Color(0x00000000),
    this.value,
    this.buffer,
    this.max = 100,
    this.duration = const Duration(milliseconds: 200),
    this.fillEndOffset = 0,
    this.fillGradient,
    this.fillBorder,
    this.reverse = false,
    this.motion = .sweep,
    this.foregroundPainter,
    this.shape = .line,
    this.strokeWidth,
    this.contentBuilder,
    this.style,
  }) : assert(strokeWidth == null || (strokeWidth > 0 && strokeWidth < double.infinity));

  /// 创建环形进度，省略 [value] 时持续旋转并伸缩圆弧。
  ///
  /// 圆弧默认使用圆头，设置 `style.borderRadius` 为 [BorderRadius.zero] 时使用方头。
  const Progress.circle({
    super.key,
    required this.color,
    this.strokeWidth,
    this.trackColor = const Color(0x00000000),
    this.bufferColor = const Color(0x00000000),
    this.value,
    this.buffer,
    this.max = 100,
    this.duration = const Duration(milliseconds: 200),
    this.fillGradient,
    this.foregroundPainter,
    this.contentBuilder,
    this.style,
  }) : assert(strokeWidth == null || (strokeWidth > 0 && strokeWidth < double.infinity)),
       shape = .circle,
       fillEndOffset = 0,
       fillBorder = null,
       reverse = false,
       motion = .sweep;

  /// 进度、轨道及缓冲层颜色，不参与主题或状态配色计算。
  final Color color, trackColor, bufferColor;

  /// 完成量，为空或非有限值时显示不确定进度。
  final double? value;

  /// 缓冲量，与完成量使用相同单位，绘制时限制在完成量与总量之间。
  final double? buffer;

  /// 总量，非正数或非有限值时使用 100。
  final double max;

  /// 确定进度的过渡时间，滑块等跟手场景使用 [Duration.zero]。
  final Duration duration;

  /// 条形完成层和缓冲层末端的像素偏移；例如填充到滑块中心后再延伸半个圆头。
  final double fillEndOffset;

  /// 完成层渐变，提供时代替 [color] 填充；着色范围为完成层自身的矩形，例如纵向渐变形成光泽。
  final Gradient? fillGradient;

  /// 条形完成层的描边，画在完成层内侧并沿用其圆角。
  final Border? fillBorder;

  /// 条形完成量、缓冲和不确定动画是否从右侧开始。不翻转内容或前景，环形忽略。
  final bool reverse;

  /// 条形不确定进度的运动方式，环形忽略。
  final ProgressMotion motion;

  /// 可选前景绘制，供刻度、指示点等视觉元素共用同一绘制节点。
  final CustomPainter? foregroundPainter;

  /// 条形或环形。
  final ProgressShape shape;

  /// 圆环线宽，单位为逻辑像素。指定后沿外径向内绘制，省略时沿用默认留白和比例。
  final double? strokeWidth;

  /// 可选内容，条形放在尾部，环形放在中央；视图不生成文字或图标。
  final Widget Function(BuildContext context, ProgressValue value)? contentBuilder;

  /// 根视图样式，圆环默认边长为 96。
  final Style? style;

  @override
  State<Progress> createState() => _ProgressState();
}
