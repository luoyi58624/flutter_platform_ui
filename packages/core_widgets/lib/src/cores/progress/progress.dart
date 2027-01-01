import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;

import '../../../flutter_widgets.dart';
import '../../styles/style/style.dart' show Style;
import '../../components/app/index.dart' show Components, TokenExt, Tokens;
import '../div/index.dart' show Div, StyleContext;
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
class const ProgressValue({
  /// 合法完成量，不确定时为 `null`。
  required final double? value,

  /// 合法总量。
  required final double max,

  /// 0 到 100 的完成百分比，不确定时为 0。
  required final double percentage,
});

/// 条形和环形进度。默认配色、尺寸和等待动画由当前设计提供。
class Progress extends StatefulWidget {
  /// 创建条形进度，省略 [value] 时显示不确定进度。
  const Progress({
    super.key,
    this.color,
    this.trackColor,
    this.bufferColor,
    this.value,
    this.buffer,
    this.max = 100,
    this.duration,
    this.fillGradient,
    this.reverse,
    this.motion,
    this.contentBuilder,
    this.style,
  }) : shape = .line,
       strokeWidth = null;

  /// 创建环形进度，省略 [value] 时持续旋转并伸缩圆弧。
  ///
  /// 圆弧默认使用圆头，设置 `style.borderRadius` 为 [BorderRadius.zero] 时使用方头。
  const Progress.circle({
    super.key,
    this.color,
    this.strokeWidth,
    this.trackColor,
    this.bufferColor,
    this.value,
    this.buffer,
    this.max = 100,
    this.duration,
    this.fillGradient,
    this.contentBuilder,
    this.style,
  }) : assert(strokeWidth == null || (strokeWidth > 0 && strokeWidth < double.infinity)),
       shape = .circle,
       reverse = false,
       motion = null;

  /// 进度、轨道及缓冲层颜色，省略时跟随设计预设。
  final Color? color, trackColor, bufferColor;

  /// 完成量，为空或非有限值时显示不确定进度。
  final double? value;

  /// 缓冲量，与完成量使用相同单位，绘制时限制在完成量与总量之间。
  final double? buffer;

  /// 总量，非正数或非有限值时使用 100。
  final double max;

  /// 确定进度的过渡时间，滑块等跟手场景使用 [Duration.zero]。
  final Duration? duration;

  /// 完成层渐变，提供时代替 [color] 填充；着色范围为完成层自身的矩形，例如纵向渐变形成光泽。
  final Gradient? fillGradient;

  /// 条形完成量、缓冲和不确定动画是否从右侧开始。省略时跟随阅读方向，环形忽略。
  final bool? reverse;

  /// 条形不确定进度的运动方式，环形忽略。
  final ProgressMotion? motion;

  /// 条形或环形。
  final ProgressShape shape;

  /// 圆环线宽，单位为逻辑像素。指定后沿外径向内绘制，省略时沿用默认留白和比例。
  final double? strokeWidth;

  /// 可选内容，条形放在尾部，环形放在中央；视图不生成文字或图标。
  final Widget Function(BuildContext context, ProgressValue value)? contentBuilder;

  /// 根视图样式，圆环默认边长为 96。
  final Style? style;

  @override
  // ignore: no_logic_in_create_state
  ProgressState createState() => Components.instance.createProgressState();
}
