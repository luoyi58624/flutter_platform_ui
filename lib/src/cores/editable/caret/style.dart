import 'package:el_annotation/el_annotation.dart' show ElFieldGenerator, ElMergeModel, ElModelGenerator;

import '../../../official_widgets.dart';

part 'style.g.dart';

/// 光标外观。所有字段可空，null 表示沿用组件的缺省值；用 [merge] 叠加多层声明。
///
/// 缺省值：显示；颜色跟随正文文字色；宽 1.5；高度等于所在视觉行的基准行距；直角；不偏移；
/// 键盘移动光标时以 80ms、[Curves.ease] 跳到目标位置；闪烁见 [ElCaretBlink]。
/// 鼠标与键盘扩选时是否显示光标由组件决定：`ElRawInput` 不显示，`ElEditor` 显示。
///
/// 以下情况光标总是不绘制，也不计时：失焦、只读、触摸选区（Android、iOS 的句柄选区）。
/// 应用不在前台或所在子树的 [TickerMode] 关闭时停止闪烁。
///
/// `merge` 逐字段叠加 [blink]，`copyWith` 可以替换整份闪烁配置。

@ElModelGenerator.copy(useAbsent: false, generateEquality: true)
@immutable
class ElCaretStyle with _$ElCaretStyle {
  /// 创建光标外观。
  const ElCaretStyle({
    this.visible,
    this.color,
    this.width,
    this.height,
    this.radius,
    this.offset,
    this.showInSelection,
    this.blink,
    this.motionDuration,
    this.motionCurve,
  }) : assert(width == null || width >= 0, 'width 不能为负'),
       assert(height == null || height > 0, 'height 必须大于 0'),
       assert(radius == null || radius >= 0, 'radius 不能为负');

  /// 不绘制光标、不计时，行尾仍按 [width] 预留光标宽度。
  static const hidden = ElCaretStyle(visible: false);

  /// 是否绘制光标；为 false 时不闪烁，但 [width] 仍参与排版，行尾照常留位。
  final bool? visible;

  /// 光标颜色，缺省跟随正文文字颜色；也是触摸选区句柄的缺省颜色。全透明时等同不绘制。
  final Color? color;

  /// 光标宽度，同时是行尾为光标预留的宽度；只读时同样预留，保证切换模式不重排。
  final double? width;

  /// 光标绘制高度；null 时等于所在视觉行的基准行距（单行定高时光标带贴合基线，不铺满撑高的行盒）。
  ///
  /// 给值时在该高度内垂直居中，超过行距时取行距。只影响绘制，见 [offset]。
  final double? height;

  /// 圆角半径。只影响绘制。
  final double? radius;

  /// 绘制位置的平移。
  ///
  /// 和 [height]、[radius] 一样只影响绘制：输入法候选框、选区句柄、放大镜、`caretGeometry`
  /// 与显露光标的滚动仍按整行的逻辑光标矩形计算，不随之漂移。
  final Offset? offset;

  /// 有选中范围时是否在活动端绘制光标（桌面端鼠标拖选与键盘扩选）。触摸选区一律不显示。
  final bool? showInSelection;

  /// 闪烁节奏，与组件的缺省值逐字段合并。
  @ElFieldGenerator(useMerge: true)
  final ElCaretBlink? blink;

  /// 光标移动动画时长，缺省沿用编辑根的 transform 过渡。
  /// [Duration.zero]（或负值）表示直接落到目标位置。
  final Duration? motionDuration;

  /// 跳动动画曲线。
  final Curve? motionCurve;
}

/// 光标闪烁节奏。所有字段可空，null 表示沿用缺省值。
///
/// 缺省值：闪烁；亮 500ms、灭 500ms；输入、移动光标或按下指针后先常亮 500ms 再开始闪烁；硬切换，不渐变。
/// 拖动光标水滴与鼠标拖选期间保持常亮。不提供闪烁回调。
@ElModelGenerator.copy(useAbsent: false, generateEquality: true)
@immutable
class ElCaretBlink with _$ElCaretBlink {
  /// 创建闪烁节奏。
  const ElCaretBlink({
    this.enabled,
    this.onDuration,
    this.offDuration,
    this.resumeDelay,
    this.fadeDuration,
    this.fadeCurve,
  });

  /// 不闪烁，光标常亮。
  static const none = ElCaretBlink(enabled: false);

  /// 是否闪烁；为 false 时光标常亮。
  final bool? enabled;

  /// 每次亮起的时长，必须大于 0。
  final Duration? onDuration;

  /// 每次熄灭的时长，必须大于 0。
  final Duration? offDuration;

  /// 输入、移动光标或按下指针后保持常亮的时长，之后进入熄灭阶段；负值按 0 处理。
  final Duration? resumeDelay;

  /// 亮灭切换的渐变时长，计入下一阶段；[Duration.zero] 为硬切换。超过阶段时长时取阶段时长，负值按 0 处理。
  final Duration? fadeDuration;

  /// 渐变曲线。
  final Curve? fadeCurve;
}
