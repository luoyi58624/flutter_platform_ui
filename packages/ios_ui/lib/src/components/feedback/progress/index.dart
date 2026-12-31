import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 任务进度。条形按阅读方向填充，环形按顺时针填充；传 null 表示没有可用的完成量。
class CupertinoProgressView extends StatelessWidget {
  /// 条形进度。默认总量为 1，也可直接传入字节数、文件数等业务单位。
  const CupertinoProgressView({
    super.key,
    this.value,
    this.total = 1,
    this.buffer,
    this.tintColor,
    this.trackColor,
    this.thickness,
    this.semanticLabel,
    this.semanticValue,
    this.animated = true,
  }) : diameter = null,
       child = null,
       assert(total > 0 && total < double.infinity),
       assert(thickness == null || thickness > 0 && thickness < double.infinity);

  /// 环形进度。中心可以放图标、百分比或暂停/继续按钮。
  const CupertinoProgressView.circular({
    super.key,
    this.value,
    this.total = 1,
    this.buffer,
    this.tintColor,
    this.trackColor,
    this.thickness,
    this.semanticLabel,
    this.semanticValue,
    this.animated = true,
    double this.diameter = 44,
    this.child,
  }) : assert(total > 0 && total < double.infinity),
       assert(diameter > 0 && diameter < double.infinity),
       assert(thickness == null || thickness > 0 && thickness <= diameter / 2);

  /// 已完成、已缓冲的量，与 [total] 使用相同单位，超出范围会截断。
  final double? value, buffer;

  /// 任务总量。
  final double total;

  /// 完成层和轨道颜色。
  final Color? tintColor, trackColor;

  /// 条形高度或环形线宽，以及环形外径。
  final double? thickness, diameter;

  /// 环形中央的内容。
  final Widget? child;

  /// 读屏任务名与自定义读数。未设置读数时报告百分比。
  final String? semanticLabel, semanticValue;

  /// 是否插值已知的进度变化。减少动态效果时静止显示未知进度。
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final tint = tintColor ?? vars.primary;
    final track =
        trackColor ??
        vars.textColor.withValues(
          alpha: contrast
              ? .28
              : vars.isDark
              ? .2
              : .12,
        );
    final buffered = tint.withValues(alpha: contrast ? .55 : .32);
    final valid = value?.isFinite == true ? value!.clamp(0.0, total) : null;
    final percentage = valid == null ? null : '${(100 * (valid / total)).round()}%';
    final duration = animated ? const Duration(milliseconds: 230) : Duration.zero;
    final size = diameter;
    return Div(
      semantics: .new(container: true, label: semanticLabel, value: semanticValue ?? percentage),
      child: size == null
          ? Progress(
              value: valid,
              max: total,
              buffer: buffer,
              trackColor: track,
              color: tint,
              bufferColor: buffered,
              reverse: Directionality.of(context) == .rtl,
              duration: duration,
              motion: .bounce,
              style: .new(height: thickness ?? skin.trackThickness, borderRadius: .circular(999)),
            )
          : Progress.circle(
              value: valid,
              max: total,
              buffer: buffer,
              trackColor: track,
              color: tint,
              bufferColor: buffered,
              duration: duration,
              strokeWidth: thickness ?? (size * .085).clamp(.5, 6.0),
              style: .new(width: size, height: size),
              contentBuilder: child == null ? null : (_, _) => child!,
            ),
    );
  }
}
