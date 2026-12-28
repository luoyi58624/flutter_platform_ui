import 'dart:math' as math;
import 'dart:ui' as ui show Gradient, lerpDouble;
import 'dart:ui';

import 'package:el_annotation/el_annotation.dart'
    show $absent, $ElGenUtil, ElMergeModel, ElModelGenerator, ElFieldGenerator, ElFieldEquality;
import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' as flutter show Border, BorderSide, BorderStyle, LinearGradient;
import 'package:flutter/rendering.dart';

import '../../../flutter_widgets.dart' show BuildContext;
import '../../cores/div/style/breakpoint.dart' show BreakpointProvider;
import '../../cores/div/style/theme_mode.dart' show ThemeModeProvider;
import 'dimension.dart' show Dimension;

part 'animation.dart';
part 'border.dart';
part 'clipper.dart';
part 'color.dart';
part 'filter.dart';
part 'gradient.dart';
part 'interaction.dart';
part 'options.dart';
part 'outline.dart';
part 'transform.dart';
part 'transition.dart';
part 'variants.dart';
part 'style.g.dart';

/// Div 的声明式样式。
@ElModelGenerator.copy()
@immutable
class Style with _$Style {
  /// 创建样式。
  const Style({
    this.vars,
    this.options,
    this.textOptions,
    // 常用文本样式
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.fontFamily,
    this.fontFamilyFallback,
    this.lineHeight,
    this.letterSpacing,
    this.wordSpacing,
    this.fontFeatureSettings,
    this.textAlign,
    this.textShadow,
    this.textDecorationLine,
    this.textDecorationColor,
    this.textDecorationStyle,
    this.textDecorationThickness,
    this.textBackgroundColor,
    this.fontVariationSettings,
    this.softWrap,
    this.textOverflow,
    this.maxLines,
    // InheritedBox (5)
    this.direction,
    this.cursor,
    this.pointerEvents,
    this.iconSize,
    this.iconColor,
    this.userSelect,
    // ResolvedBox (26)
    this.width,
    this.height,
    this.widthFactor,
    this.heightFactor,
    this.bgColor,
    this.padding,
    this.margin,
    this.alignment,
    this.border,
    this.borderRadius,
    this.clipPath,
    this.boxShadow,
    this.minWidth,
    this.maxWidth,
    this.minHeight,
    this.maxHeight,
    this.opacity,
    this.transform,
    this.transformOrigin,
    this.clipBehavior,
    this.gradient,
    this.backgroundImage,
    this.outline,
    this.aspectRatio,
    this.filter,
    this.backdropFilter,
    // Responsive breakpoint variants (5) — 优先级低于全部交互变体
    this.xs,
    this.sm,
    this.md,
    this.lg,
    this.xl,
    // 状态变体
    this.onHover,
    this.onTap,
    this.onFocus,
    this.onFocusVisible,
    this.onFocusWithin,
    this.onSelected,
    this.onDisabled,
    this.onSelection,
    this.onDark,
    // Transitions
    this.transition,
    // Keyframe animation
    this.animation,
    // Enter starting style
    this.starting,
  }) : _plain =
           onHover == null &&
           onTap == null &&
           onSelected == null &&
           onDisabled == null &&
           onDark == null &&
           onFocus == null &&
           onFocusVisible == null &&
           onFocusWithin == null &&
           xs == null &&
           sm == null &&
           md == null &&
           lg == null &&
           xl == null &&
           onSelection == null &&
           starting == null &&
           transition == null &&
           animation == null,
       assert(
         clipPath == null || borderRadius == null,
         '裁剪/圆角字段互斥：声明 clipPath 时，borderRadius 会被忽略 '
         '（优先级 clipPath > borderRadius）',
       );

  // 环境、事件、焦点、动画和样式求值共用。const 声明在编译期判定，
  // 不让每个节点的每个入口重复检查整组字段。
  final bool _plain;

  /// 样式或任一嵌套变体声明了 [onFocus] / [onFocusVisible] 时为 true。
  static bool hasFocusStyle(Style? style) => StyleVariants.hasFocusableVariantOf(style);

  /// 按 Div 的级联顺序解析主题与断点。向外部控件传递样式时可同时指定选中和禁用状态。
  Style resolveEnvironment(BuildContext context, {bool selected = false, bool disabled = false}) {
    final states = StyleVariants.mergeInteractionStates(
      previous: StyleVariants.readEnvironmentStates(context, this),
      selected: selected,
      disabled: disabled,
    );
    return StyleVariants.activeVariantsOf(this, states).fold(this, (style, variant) => style.merge(variant));
  }

  /// 按 Style 长度规则将数字或百分比字符串换算成逻辑像素，百分比参照 [available]；auto 或无效值返回 null。
  static double? resolveLength(Object? value, double available) => Dimension.parse(value)?.resolve(available);

  /// 将 [style] 自身声明的文字字段转换为 Flutter [TextStyle]，不含继承值。
  static TextStyle toTextStyle(Style? style) => TextStyle(
    color: style?.color,
    fontSize: style?.fontSize,
    fontWeight: style?.fontWeight,
    fontStyle: style?.fontStyle,
    fontFamily: style?.fontFamily,
    fontFamilyFallback: style?.fontFamilyFallback,
    height: style?.lineHeight,
    leadingDistribution: style?.textOptions?.leadingDistribution,
    letterSpacing: style?.letterSpacing,
    wordSpacing: style?.wordSpacing,
    fontFeatures: style?.fontFeatureSettings,
    fontVariations: style?.fontVariationSettings,
    textBaseline: style?.textOptions?.textBaseline,
    decoration: style?.textDecorationLine,
    decorationColor: style?.textDecorationColor,
    decorationStyle: style?.textDecorationStyle,
    decorationThickness: style?.textDecorationThickness,
    backgroundColor: style?.textBackgroundColor,
    shadows: style?.textShadow,
  );

  /// 后代可读取的变量。按 key 继承，同类型的 [ElMergeModel] 逐字段合并，其余值由当前层及命中变体覆盖。
  /// 可用常量或枚举作为键，在上层组件中约定变量的语义。
  /// 变量值按运行时类型和自身相等性比较，声明后请勿原地修改表或值。
  @ElFieldGenerator(useMerge: true, equality: ElFieldEquality.typedMap)
  final Map<Object, Object>? vars;

  /// 当前视图的渲染配置，不继承，只能在基础样式中声明。
  @ElFieldGenerator(useMerge: true)
  final StyleOptions? options;

  /// 仅作用于当前文本的高级配置，不继承且不接受状态、断点、入场或关键帧变体。
  @ElFieldGenerator(useMerge: true)
  final TextOptions? textOptions;

  /// 文本色。继承字段。
  final Color? color;

  /// 字号。继承字段。
  final double? fontSize;

  /// 字重。继承字段。保持强类型 `FontWeight?`——不做 var 槽，否则
  /// `fontWeight: .w500` 点简写失去类型上下文。
  final FontWeight? fontWeight;

  /// 字形（斜体）。继承字段。
  final FontStyle? fontStyle;

  /// 字体族。继承字段。
  final String? fontFamily;

  /// 字体回退族列表。继承字段。
  final List<String>? fontFamilyFallback;

  /// OpenType 字体特性（CSS `font-feature-settings`，如 `tnum` / `liga` / `smcp`）。
  /// 继承字段。
  final List<FontFeature>? fontFeatureSettings;

  /// 装饰线颜色（CSS `text-decoration-color`，独立于文字色）。继承字段。
  ///
  final Color? textDecorationColor;

  /// 装饰线样式（CSS `text-decoration-style`，实线/虚线/波浪线等）。继承字段。
  final TextDecorationStyle? textDecorationStyle;

  /// 装饰线粗细（CSS `text-decoration-thickness`）。继承字段。
  final double? textDecorationThickness;

  /// 可变字体轴设置（CSS `font-variation-settings`，如 `wght` / `wdth` / `slnt`）。继承字段。
  /// 按 Flutter 规则原样传递，显式 wght 覆盖 fontWeight；空列表清除继承轴。
  final List<FontVariation>? fontVariationSettings;

  /// 行高倍数。继承字段。
  final double? lineHeight;

  /// 字符间距。继承字段。
  final double? letterSpacing;

  /// 单词间距。继承字段。
  final double? wordSpacing;

  /// 文本对齐。继承字段。
  final TextAlign? textAlign;

  /// 文本阴影。继承字段。
  final List<Shadow>? textShadow;

  /// 文本装饰线类型（CSS `text-decoration-line`）。非继承字段。
  final TextDecoration? textDecorationLine;

  /// 文本背景色。非继承字段。
  final Color? textBackgroundColor;

  /// 软换行。非继承字段。
  final bool? softWrap;

  /// 文本溢出策略（CSS `text-overflow` 的 Flutter 子集）。非继承字段。
  final TextOverflow? textOverflow;

  /// 最大行数。非继承字段。
  final int? maxLines;

  /// 文本方向（CSS `direction`，LTR / RTL）。继承字段。
  final TextDirection? direction;

  /// 鼠标光标。继承字段。
  final MouseCursor? cursor;

  /// 指针命中行为（CSS `pointer-events` 子集，见 [PointerEvents]）。继承字段：
  /// [PointerEvents.none] 使节点自身与非 Div 内容对指针透明（命中穿透到下层），
  /// Div 后代显式声明 [PointerEvents.auto] 可局部重新启用。整棵子树穿透用 [PointerEvents.ignore]。
  final PointerEvents? pointerEvents;

  /// 图标字号。继承字段。
  final double? iconSize;

  /// 图标颜色。继承字段。
  final Color? iconColor;

  /// 选中文本行为（CSS `user-select` 子集，见 [UserSelect]）。只由
  /// [DocsSelection] / 参与者的选区注册逻辑读取，不进入 cascade；
  /// 自下而上**最近显式声明**生效（auto / 未声明继续向上，text / all
  /// 抵消祖先 none，all 原子整选）。
  final UserSelect? userSelect;

  /// 节点宽度。
  final Object? width;

  /// 节点高度。接受形态同 [width]；**auto 决策流程相同**（轴对调，百分比
  /// 参照 containing 可用高度）。
  final Object? height;

  /// auto 宽度相对自然盒宽度的系数，作用等同 Flutter Align.widthFactor。
  final double? widthFactor;

  /// auto 高度相对自然盒高度的系数，作用等同 Flutter Align.heightFactor。
  final double? heightFactor;

  /// 节点背景色（CSS `background-color`）。
  final Color? bgColor;

  /// 原生内边距，支持物理边和逻辑边，按当前文字方向解析。
  final EdgeInsetsGeometry? padding;

  /// 外边距。Layout 影响。形态同 [padding]（支持负值边）。
  final EdgeInsetsGeometry? margin;

  /// 单 child 在节点内容区内的对齐（Flutter `Container.alignment` 语义）。
  /// 子对齐。null = 贴左上（不显式撑满父）。
  /// 多子对齐请用外层 `Row` / `Column` / `Stack`。
  final AlignmentGeometry? alignment;

  /// 边框。**仅绘制，永不参与布局**（2026-07-04 用户裁决——同 [outline]，
  /// 只是允许精确绘制具体某条边）。不占 content 空间、不进 intrinsic、不影响
  /// 子/兄弟位置；hover/tap 改边框粗细不会引起周围元素平移。
  final Border? border;

  /// 圆角。Paint-only。
  final BorderRadiusGeometry? borderRadius;

  /// 裁剪路径（CSS `clip-path`，由 Flutter 的 CustomClipper 提供形状）。Paint-only。
  final CustomClipper<Path>? clipPath;

  /// 盒阴影列表。外阴影只显示在盒外，不会透过半透明背景；内阴影用 `BoxShadow(inset: true)`。
  final List<BoxShadow>? boxShadow;

  /// 最小宽度约束。形态同 [width]（数值或百分比）。
  /// [width] 为 auto 时：抬高盒宽下限，也会抬高传给 child 的 minWidth。
  final Object? minWidth;

  /// 最大宽度约束。形态同 [width]。auto 时：cap 盒宽上限（优先级高于 hug）。
  final Object? maxWidth;

  /// 最小高度约束。形态同 [width]。Layout 影响。
  final Object? minHeight;

  /// 最大高度约束。形态同 [width]。Layout 影响。
  final Object? maxHeight;

  /// 透明度（0~1）。Paint-only。
  final double? opacity;

  /// 视觉变换。Paint-only。
  final Transform? transform;

  /// 变换原点对齐（CSS `transform-origin`）。Paint-only。
  final AlignmentGeometry? transformOrigin;

  /// 裁剪行为。Paint-only。
  final Clip? clipBehavior;

  /// 渐变背景。Paint-only。Paint 顺序：bgColor < backgroundImage < gradient（CSS 短手默认）。
  ///
  final Gradient? gradient;

  /// 背景图（CSS `background-image`，含 fit/alignment/repeat）。Paint-only。Paint 顺序：在 bgColor 之上、
  /// gradient 之下。
  final DecorationImage? backgroundImage;

  /// 轮廓描边，仅参与绘制，不影响布局；支持向内、居中和向外扩散。
  ///
  /// [Outline] 聚合宽度、颜色、渐变、偏移与扩散方式。
  /// 自动支持 null ↔ value 平滑过渡（width / color alpha / offset 同时从 0 渐入）
  /// 与自适应圆角外推算法（解决小圆角 + 大 offset 时变胶囊的失真）。
  final Outline? outline;

  /// 宽高比（width÷height）。Layout 影响 —— 与 width/height/min-max 协同。
  ///
  final double? aspectRatio;

  /// 自身滤镜（CSS `filter`）。Paint-only。
  final Filter? filter;

  /// 背景滤镜（CSS `backdrop-filter`）。只在盒内显示滤镜效果，不裁剪外阴影、轮廓或子项。
  final Filter? backdropFilter;

  /// 响应式：处于极小布局（<=320）时生效。
  @ElFieldGenerator(useMerge: true)
  final Style? xs;

  /// 响应式：处于移动端布局（<=640）时生效。见 [xs] 优先级说明。
  @ElFieldGenerator(useMerge: true)
  final Style? sm;

  /// 响应式：处于平板布局（<=1024）时生效。见 [xs] 优先级说明。
  @ElFieldGenerator(useMerge: true)
  final Style? md;

  /// 响应式：处于桌面布局（<=1920）时生效。见 [xs] 优先级说明。
  @ElFieldGenerator(useMerge: true)
  final Style? lg;

  /// 响应式：处于超大桌面布局（<=2560）时生效。见 [xs] 优先级说明。
  @ElFieldGenerator(useMerge: true)
  final Style? xl;

  /// 鼠标悬停状态变体。
  @ElFieldGenerator(useMerge: true)
  final Style? onHover;

  /// 指针或键盘按压时的反馈样式，点击回调由 `Event.onTap` 声明。
  @ElFieldGenerator(useMerge: true)
  final Style? onTap;

  /// 节点获取焦点状态变体。
  @ElFieldGenerator(useMerge: true)
  final Style? onFocus;

  /// 键盘导航焦点变体：Tab 或实际键盘换焦开启，鼠标或触摸按下收起。
  /// 方向键单纯用于滚动或编辑时不会开启。
  /// 普通文字输入、程序聚焦与生命周期恢复不会自行开启；同一 View 内的
  /// 后续焦点转移沿用导航状态。焦点环声明在这里，优先级紧邻 [onFocus] 之上。
  @ElFieldGenerator(useMerge: true)
  final Style? onFocusVisible;

  /// 节点或后代获取焦点状态变体。
  @ElFieldGenerator(useMerge: true)
  final Style? onFocusWithin;

  /// 组件处于选中状态时应用的样式。
  ///
  /// 同层声明中覆盖 [onFocusVisible]，可继续由 [onDark] 和 [onDisabled] 覆盖。
  @ElFieldGenerator(useMerge: true)
  final Style? onSelected;

  /// 禁用状态变体。
  @ElFieldGenerator(useMerge: true)
  final Style? onDisabled;

  /// 内容被选中时的样式。背景色与文字色分别沿 Div 祖先链继承。
  @ElFieldGenerator(useMerge: true)
  final Style? onSelection;

  /// 暗色主题状态变体。
  @ElFieldGenerator(useMerge: true)
  final Style? onDark;

  /// 字段过渡声明列表。同字段后定义的覆盖前定义的。
  ///
  /// **整体替换**（CSS `transition` 单条声明口径）：merge 后表非 null 即整表
  /// 覆前表，合并时不逐项追加。
  final List<Transition>? transition;

  /// 关键帧动画声明列表（CSS `animation` + `@keyframes` 等价物，见 [Animation]）。
  ///
  /// **整体替换**（同 [transition]）：变体声明的表按 longhand 覆盖语义整表替换
  /// base 表（如 `onHover: Style(animation: [])` 在 hover 时停掉全部动画）。
  /// 同字段被多条动画覆盖时靠后者胜出（CSS `animation-name` 列表序）。
  /// 动画驱动的字段变化不触发 transition（CSS 口径）。
  final List<Animation>? animation;

  /// 入场起始样式（CSS `@starting-style` 等价物）。
  @ElFieldGenerator(useMerge: true)
  final Style? starting;
}
