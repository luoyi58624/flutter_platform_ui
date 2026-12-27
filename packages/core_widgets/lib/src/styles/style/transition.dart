part of 'style.dart';

/// 所有可动画字段的 ID 枚举。
enum TransitionField {
  // ===== Group: 常用文本样式 =====

  /// 文本色。
  color(isInherited: true, affectsPaint: true),

  /// 字号。
  fontSize(isInherited: true, affectsLayout: true),

  /// 字重。
  fontWeight(isInherited: true, affectsLayout: true),

  /// 字形（斜体）。
  fontStyle(isInherited: true, affectsLayout: true),

  /// 字体族。
  fontFamily(isInherited: true, affectsLayout: true),

  /// 行高（[TextStyle.height] 倍数）。
  lineHeight(isInherited: true, affectsLayout: true),

  /// 字符间距。
  letterSpacing(isInherited: true, affectsLayout: true),

  /// 单词间距。
  wordSpacing(isInherited: true, affectsLayout: true),

  /// 文本对齐。
  textAlign(isInherited: true, affectsLayout: true),

  /// 文本阴影列表。
  textShadow(isInherited: true, affectsPaint: true),

  /// 文本装饰（下划线 / 中划线 等）。
  textDecorationLine(affectsPaint: true),

  /// 装饰线颜色（独立于文字色）。
  textDecorationColor(isInherited: true, affectsPaint: true),

  /// 装饰线样式（实线/虚线/波浪线等）。
  textDecorationStyle(isInherited: true, affectsPaint: true),

  /// 装饰线粗细（相对 fontSize 的倍数）。
  textDecorationThickness(isInherited: true, affectsPaint: true),

  /// 字体回退族列表（fontFamily 失败时按序尝试）。
  fontFamilyFallback(isInherited: true, affectsLayout: true),

  /// OpenType 字体特性（`tnum`/`liga`/`smcp` 等）。
  fontFeatureSettings(isInherited: true, affectsLayout: true),

  /// 文本背景色（vs `bgColor` 是节点背景）。
  textBackgroundColor(affectsPaint: true),

  /// 是否允许软换行。
  softWrap(affectsLayout: true),

  /// 文本溢出策略。
  textOverflow(affectsLayout: true, affectsPaint: true),

  /// 最大行数。
  maxLines(affectsLayout: true),

  /// Variable Font 的可变轴（`wght` / `wdth` 等）。继承字段。
  fontVariationSettings(isInherited: true, affectsLayout: true),

  // ===== Group: InheritedBox (5) =====

  /// 文本方向（LTR / RTL）。
  direction(isInherited: true, affectsLayout: true),

  /// 鼠标光标。
  cursor(isInherited: true),

  /// 指针命中行为（离散字段，不参与过渡）。
  pointerEvents(isInherited: true),

  /// 图标字号（独立于文本字号通道，图标 glyph 专用）。
  iconSize(isInherited: true, affectsLayout: true),

  /// 图标颜色（独立于文字色通道，图标 glyph 专用）。
  iconColor(isInherited: true, affectsPaint: true),

  // ===== Group: ResolvedBox (26) =====

  /// 节点宽度（像素）。
  width(affectsLayout: true),

  /// 节点高度（像素）。
  height(affectsLayout: true),

  /// auto 宽度相对自然盒宽度的系数。Layout 影响。
  widthFactor(affectsLayout: true),

  /// auto 高度相对自然盒高度的系数。Layout 影响。
  heightFactor(affectsLayout: true),

  /// 节点背景色。
  bgColor(affectsPaint: true),

  /// 内边距。影响布局。
  padding(affectsLayout: true),

  /// 外边距。影响布局。
  margin(affectsLayout: true),

  /// 单 child 在容器内的对齐（Flutter `Container.alignment` 语义）。Layout 影响。
  alignment(affectsLayout: true),

  /// 边框。Paint-only（2026-07-04 用户裁决：border 仅绘制，不参与布局）。
  border(affectsPaint: true),

  /// 圆角。Paint-only（不影响 box 尺寸）。[BorderRadiusGeometry]
  /// 自研类型，吸收旧 round / circle 枚举值（独立 transition 通道随之消失，
  /// 单 borderRadius 通道 last-wins，计划 §0.7 用户知情接受）。
  borderRadius(affectsPaint: true),

  /// 自定义裁剪形状（[CustomClipper]\<Path\>）。Paint-only，lerp = step。
  clipPath(affectsPaint: true),

  /// 盒阴影列表。Paint-only。
  boxShadow(affectsPaint: true),

  /// 最小宽度约束。Layout 影响。
  minWidth(affectsLayout: true),

  /// 最大宽度约束。Layout 影响。
  maxWidth(affectsLayout: true),

  /// 最小高度约束。Layout 影响。
  minHeight(affectsLayout: true),

  /// 最大高度约束。Layout 影响。
  maxHeight(affectsLayout: true),

  /// 透明度（0~1）。Paint-only。
  opacity(affectsPaint: true),

  /// 变换矩阵。Paint-only。
  transform(affectsPaint: true),

  /// 变换原点对齐。Paint-only。
  transformOrigin(affectsPaint: true),

  /// 裁剪行为。Paint-only。
  clipBehavior(affectsPaint: true),

  /// 渐变背景（线性 / 径向 / 扫描）。Paint-only。在 backgroundImage 之上、children 之下。
  gradient(affectsPaint: true),

  /// 背景图（DecorationImage 含 image/fit/alignment/repeat）。Paint-only。
  /// 在 bgColor 之上、gradient 之下。
  backgroundImage(affectsPaint: true),

  /// 轮廓描边（[Outline] 聚合宽度、颜色、渐变、偏移与扩散方式）。
  /// Paint-only。**永远不影响 layout**。
  outline(affectsPaint: true),

  /// 宽高比（width÷height）。Layout 影响 —— 与 width/height/min-max 协同。
  aspectRatio(affectsLayout: true),

  /// 自身滤镜（[Filter] 聚合：blur / saturate / brightness / contrast /
  /// grayscale / sepia / invert / hueRotate / opacity）。Paint-only。
  /// 作用于节点全部视觉，模糊溢出边界不裁剪。
  filter(affectsPaint: true),

  /// backdrop filter（毛玻璃 / 背景模糊，[Filter] 聚合）。Paint-only。
  /// 默认按节点视觉边界裁剪滤镜区域，且不影响 shadow / border / outline。
  backdropFilter(affectsPaint: true);

  const TransitionField({this.isInherited = false, this.affectsLayout = false, this.affectsPaint = false})
    : assert(isInherited || affectsLayout || affectsPaint);

  /// 是否随父快照向后代传播。当前层仍可显式覆盖。
  @internal
  final bool isInherited;

  /// 是否影响文字排版或盒子约束。
  @internal
  final bool affectsLayout;

  /// 是否影响绘制；与布局标记独立，文字溢出同时影响两者。
  @internal
  final bool affectsPaint;
}

/// 字段过渡声明。`Style.transition` 的元素类型。
@immutable
class Transition {
  /// 单字段过渡。
  const Transition.field(
    TransitionField field, [
    this.duration = const Duration(milliseconds: 250),
    this.curve = Curves.ease,
    this.delay = Duration.zero,
  ]) : _fieldsSet = const <TransitionField>{},
       _singleField = field;

  /// 多字段过渡。入参须为 Set 以保证 O(1) 命中（const Set literal `{...}` 即可）。
  const Transition.fields(
    Set<TransitionField> fields, [
    this.duration = const Duration(milliseconds: 250),
    this.curve = Curves.ease,
    this.delay = Duration.zero,
  ]) : _fieldsSet = fields,
       _singleField = null;

  /// 所有字段过渡。
  const Transition.all([
    this.duration = const Duration(milliseconds: 250),
    this.curve = Curves.ease,
    this.delay = Duration.zero,
  ]) : _fieldsSet = null,
       _singleField = null;

  /// 过渡时长。
  final Duration duration;

  /// 缓动曲线。
  final Curve curve;

  /// 延迟。
  final Duration delay;

  /// 适用的字段集（仅 [Transition.fields] 用到，公开为 Iterable 以兼容旧 API）。
  Iterable<TransitionField> get fields => _fieldsSet ?? const <TransitionField>{};

  // null 集合表示 all；单字段另存枚举，避免为它创建 Set。
  final Set<TransitionField>? _fieldsSet;
  final TransitionField? _singleField;

  /// 是否覆盖某字段。
  bool covers(TransitionField field) =>
      _fieldsSet == null || (_singleField == null ? _fieldsSet.contains(field) : _singleField == field);

  /// 是否通过 [Transition.field] 或 [Transition.fields] 显式指定该字段，不含 [Transition.all]。
  bool explicitlyCovers(TransitionField field) => _fieldsSet != null && covers(field);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Transition) return false;
    return duration == other.duration &&
        curve == other.curve &&
        delay == other.delay &&
        _singleField == other._singleField &&
        setEquals(_fieldsSet, other._fieldsSet);
  }

  @override
  int get hashCode => Object.hash(
    duration,
    curve,
    delay,
    _singleField,
    _fieldsSet == null ? null : Object.hashAllUnordered(_fieldsSet),
  );
}
