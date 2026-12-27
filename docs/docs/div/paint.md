<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 边框、绘制与变换

```dart
import 'package:core_widgets/style.dart';
```

以下是 `Style` 使用的装饰类型。和 Flutter 同名时为导入加前缀。尺寸默认使用逻辑像素，部分描边与阴影可由 [StyleOptions](./style#styleoptions) 改用物理像素。

## BoxShadow {#boxshadow}

支持 CSS 内阴影的 `flutter.BoxShadow` 兼容扩展。 可直接放入 `Style.boxShadow` 的 `List&lt;flutter.BoxShadow>`，因此既有 Flutter `flutter.BoxShadow` 调用无需迁移。`inset: true` 时阴影在盒子背景之上、内容之前 绘制，并严格裁剪到当前盒子的圆角边界内。

继承 `flutter.BoxShadow` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 BoxShadow 的完整长签名与默认参数
```dart
const BoxShadow({
  Color color = const Color(_kColorDefault),
  Offset offset = Offset.zero,
  double blurRadius = 0.0,
  double spreadRadius = 0.0,
  BlurStyle blurStyle = BlurStyle.normal,
  bool inset = false,
})

BoxShadow copyWith({
  Color? color,
  Offset? offset,
  double? blurRadius,
  double? spreadRadius,
  BlurStyle? blurStyle,
  bool? inset,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `BoxShadow(…)` | 创建盒阴影，inset 控制绘制在盒内或盒外。 |
| `final bool inset` | 是否按 CSS inset shadow 语义绘制。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |
| `BoxShadow scale(double factor)` | 按比例缩放偏移、模糊与扩散尺寸。 |
| `static BoxShadow? lerp(BoxShadow? a, BoxShadow? b, double t)` | 对 `flutter.BoxShadow` 和 `BoxShadow` 都适用的插值；inset 是离散属性，动画中点切换。 color 分量覆盖为 `PremulColor.lerp`（预乘 alpha）：阴影色几乎总是半透明， Flutter `flutter.BoxShadow.lerp` 的直通道插值在 alpha 差异大的两端间会产生偏暗 中间帧。几何分量（offset / blur / spread）沿用 Flutter 插值。 |
| `static List<BoxShadow>? lerpList(List<BoxShadow>? a, List<BoxShadow>? b, double t)` | 保留 `BoxShadow.inset` 的阴影列表插值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## BorderStyle {#borderstyle}

边框线型（CSS `border-style` 常用子集）。 替代 Flutter `flutter.BorderStyle`（只有 solid/none，装不下虚线）。统一 dashed / dotted 边框的分段几何按中心线轮廓缓存为 dash `Path`，轮廓不变（如纯颜色过渡）时 直接复用，每帧只发一条 drawPath——线型不改变边框的几何/布局语义（border 恒 paint-only）。

| 声明 | 说明 |
| --- | --- |
| `static const BorderStyle solid` | 实线（默认）。 |
| `static const BorderStyle dashed` | 虚线：dash ≈ 3×width、间隔 ≈ 3×width，按周长（闭环）/段长（单边）微调 整数段数避免接缝与断头。 |
| `static const BorderStyle dotted` | 点线：圆点直径 = width、中心距 ≈ 2×width（round cap 成圆）。 |
| `static const BorderStyle none` | 不绘制。 |
| `static const List<BorderStyle> values` | 按声明顺序列出全部枚举值。 |

## BorderSide {#borderside}

自研边框单边值类型（`Border` 的组成单元）。

::: details 展开 BorderSide 的完整长签名与默认参数
```dart
const BorderSide({
  double? borderWidth = 1.0,
  Color? borderColor = const Color(0xFF000000),
  BorderStyle borderStyle = BorderStyle.solid,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `BorderSide(…)` | 创建单边。 |
| `static const BorderSide none` | 无边 sentinel（borderStyle = none，paint 跳过）。 |
| `final double? borderWidth` | 边宽。 |
| `final Color? borderColor` | 边色。直接使用 Color 值。 |
| `final BorderStyle borderStyle` | 边样式。`BorderStyle.none` = 不绘制。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `double resolveWidth()` | 消费点解析边宽到像素。 |
| `BorderSide copyWith({double? borderWidth, Color? borderColor, BorderStyle? borderStyle})` | 副本。 |
| `static BorderSide lerp(BorderSide a, BorderSide b, double t)` | 在两个边线声明间插值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## BorderAlign {#borderalign}

边框与轮廓相对视觉盒的绘制位置，始终不占布局空间。

| 声明 | 说明 |
| --- | --- |
| `static const BorderAlign inside` | 完全落盒内（Border 默认）：外缘贴盒边缘、带宽向盒内铺。CSS/Element 观感， 且绝不会被紧贴的后绘制兄弟背景盖掉（2026-07-16 裁决改默认的动因）。 |
| `static const BorderAlign center` | 骑盒边缘中心线：半宽出盒。出盒部分可能被紧贴的后绘制兄弟盖掉， 慎用于与邻居零间距的布局。 |
| `static const BorderAlign outside` | 完全落盒外：内缘贴盒边缘、带宽向盒外铺（outline 观感）。同样可能 被后绘制兄弟盖掉。 |
| `static const List<BorderAlign> values` | 按声明顺序列出全部枚举值。 |

## Border {#border}

四边独立或统一声明的边框，支持实线、虚线和点线。

::: details 展开 Border 的完整长签名与默认参数
```dart
const Border.only({
  BorderSide borderTop = BorderSide.none,
  BorderSide borderRight = BorderSide.none,
  BorderSide borderBottom = BorderSide.none,
  BorderSide borderLeft = BorderSide.none,
  BorderAlign align = BorderAlign.inside,
})

const Border.all({
  double? borderWidth = 1.0,
  Color? borderColor = const Color(0xFF000000),
  BorderStyle borderStyle = BorderStyle.solid,
  BorderAlign align = BorderAlign.inside,
})

const Border.symmetric({
  BorderSide horizontal = BorderSide.none,
  BorderSide vertical = BorderSide.none,
  BorderAlign align = BorderAlign.inside,
})

Border copyWith({
  BorderSide? borderTop,
  BorderSide? borderRight,
  BorderSide? borderBottom,
  BorderSide? borderLeft,
  BorderAlign? align,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Border.only(…)` | 四边独立声明。未传的边为 `BorderSide.none`。 |
| `Border.all(…)` | 四边统一声明；保存原始值，让构造保持 const。 |
| `const Border.fromSide(BorderSide side, {BorderAlign align = BorderAlign.inside})` | 从单边构造四边统一边框。 |
| `Border.symmetric(…)` | 对称声明：horizontal = borderTop+borderBottom，vertical = borderLeft+borderRight（对齐 `flutter.Border.symmetric` 语义）。 |
| `final BorderAlign align` | 摆位（inside / center / outside），整框统一，默认 inside。 |
| `BorderSide get borderTop` | 上边。 |
| `BorderSide get borderRight` | 右边。 |
| `BorderSide get borderBottom` | 下边。 |
| `BorderSide get borderLeft` | 左边。 |
| `bool get isUniform` | 四边等值（paint uniform 快路径判据，对齐 `flutter.Border.isUniform` 心智）。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `Border? resolveToFlutterBorder()` | 尝试转换为 Flutter 的边框声明。 |
| `copyWith(…)` | 副本。 |
| `static Border? lerp(Border? a, Border? b, double t)` | 值级插值：null 侧 step（多 side 场景无通用零值替换，沿用旧 `FieldLerp.border` 的 step 兜底口径，完成态由 driver 写回）；align 是 离散枚举，step。两端都是统一边框时只插值一条边，四边共享结果。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## Clipper {#clipper}

Div 自定义裁剪形状预设集。

继承 `flutter.CustomClipper` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const Clipper()` | 创建可扩展的视图裁剪器。 |
| `const factory Clipper.triangle({AxisDirection pointTo})` | 三角形。`pointTo` 顶点朝向，对边为底边。 |
| `const factory Clipper.arrow({AxisDirection pointTo, double headRatio})` | 箭头形（带方向的指示形）。 `pointTo` 朝向；`headRatio` 箭头三角段占的比例 `[0, 1]`，剩余为矩形杆部。 |
| `const factory Clipper.diamond()` | 菱形（4 个边中点连成）。 |
| `const factory Clipper.parallelogram({double skew})` | 平行四边形。 `skew` 顶/底两边水平偏移比 `[-1, 1]`：正 = 右倾（顶边右移），负 = 左倾。 |
| `const factory Clipper.trapezoid({double topRatio})` | 等腰梯形。 `topRatio` 顶边相对底边的比例 `[0, 1]`：0 = 三角形，1 = 矩形。 |
| `const factory Clipper.star({int points, double innerRatio})` | 星形。 `points` 角数（≥3）；`innerRatio` 内顶点距中心相对外顶点距中心 `[0, 1]`。 中心 = box 中心，外半径 = `min(borderWidth, height) / 2`。 |
| `const factory Clipper.polygon({int sides, double rotation})` | 正多边形（中心对称 n 边形）。 `sides` 边数（≥3）；`rotation` 起始角偏移（弧度）。 `rotation = 0` 时第一个顶点在右（数学约定），`-π/2` 时在上。 |

## Filter {#filter}

滤镜聚合值对象 —— CSS `filter` / `backdrop-filter` 的 Div 对应。

::: details 展开 Filter 的完整长签名与默认参数
```dart
const Filter({
  double? blur,
  double? blurX,
  double? blurY,
  double? saturate,
  double? brightness,
  double? contrast,
  double? grayscale,
  double? sepia,
  double? invert,
  double? hueRotate,
  double? opacity,
})

Filter copyWith({
  double? blur,
  double? blurX,
  double? blurY,
  double? saturate,
  double? brightness,
  double? contrast,
  double? grayscale,
  double? sepia,
  double? invert,
  double? hueRotate,
  double? opacity,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Filter(…)` | 创建。全字段可选，只声明需要的分量。 |
| `static const Filter identity` | 恒等滤镜 —— 视觉上完全等价"未声明 filter"。 **作用**：`lerp` 在单侧 null 时把 null 替换成 `identity`，让所有分量 从恒等值平滑过渡到目标值（模糊渐入、饱和度渐变），避免硬切。 |
| `final double? blur` | 高斯模糊 —— CSS `blur(x)`，数值即 stdDeviation（sigma），**与 CSS 像素值一一对应，零换算**。`num`。 |
| `final double? blurX` | 水平方向模糊 sigma（各向异性进阶用法）。`num`。 |
| `final double? blurY` | 垂直方向模糊 sigma。`num`。 |
| `final double? saturate` | 饱和度 —— CSS `saturate(x)`。1 = 不变，0 = 完全去饱和，>1 过饱和。 `num`。 |
| `final double? brightness` | 亮度 —— CSS `brightness(x)`。1 = 不变，0 = 全黑，>1 提亮。 `num`。 |
| `final double? contrast` | 对比度 —— CSS `contrast(x)`。1 = 不变，0 = 全灰。`num`。 |
| `final double? grayscale` | 灰度 —— CSS `grayscale(x)`。0 = 不变，1 = 完全灰度。`num`。 |
| `final double? sepia` | 褐色 —— CSS `sepia(x)`。0 = 不变，1 = 完全褐色。`num`。 |
| `final double? invert` | 反相 —— CSS `invert(x)`。0 = 不变，1 = 完全反相。`num`。 |
| `final double? hueRotate` | 色相旋转 —— CSS `hue-rotate(xdeg)`，单位**度**。0 = 不变。 `num`。 |
| `final double? opacity` | 滤镜内透明度 —— CSS `opacity(x)` 滤镜函数。1 = 不变。`num`。 |
| `bool get isIdentity` | 是否所有分量都未声明（恒等滤镜，消费点可跳过 layer）。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `copyWith(…)` | 副本工厂（手写 copyWith，不依赖 generator）。 |
| `static Filter? lerp(Filter? a, Filter? b, double t)` | 平滑插值。 **空值语义**：单侧 null 用 `identity` 替换 —— 每个分量从各自的 CSS 恒等默认值（blur 0 / saturate 1 / grayscale 0…）渐入 / 渐出，视觉连续。 完成态由 driver 写回原 to（含 null），committed 层不残留 identity。 |
| `ImageFilter? resolveToImageFilter()` | 消费点解析：折算成 `dart:ui` `ImageFilter`（blur 与颜色矩阵按需 compose），恒等滤镜返回 null（跳过 layer，零开销）。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## LinearGradient {#lineargradient}

CSS 语义的线性渐变：固定 `angle` 角度，渲染方向与盒子宽高比无关， 对齐 `linear-gradient(&lt;angle>, ...)`。

继承 `flutter.Gradient` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 LinearGradient 的完整长签名与默认参数
```dart
const LinearGradient({
  required double angle,
  required List<Color> colors,
  List<double>? stops,
  TileMode tileMode = TileMode.clamp,
  GradientTransform? transform,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `LinearGradient(…)` | 创建 CSS 语义线性渐变。`colors` 至少两色；`stops` 非 null 时长度须与 `colors` 一致（0..1，对应 CSS 的百分比 stop）。 |
| `final double angle` | CSS 现代语法角度（度）：0 指上、顺时针增长。 |
| `final TileMode tileMode` | 渐变线两端之外的平铺方式（对齐 `flutter.LinearGradient.tileMode`）。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `({Offset begin, Offset end}) resolvePoints(Rect rect)` | 按 CSS 规则解析渐变线两端点（拆出来供几何单测，不必采样像素）。 |
| `Shader createShader(Rect rect, {TextDirection? textDirection})` | 根据绘制矩形构造着色器。 |
| `LinearGradient scale(double factor)` | 按比例调整渐变各颜色的透明度。 |
| `LinearGradient withOpacity(double opacity)` | 为渐变各颜色设置透明度。 |
| `Gradient? lerpFrom(Gradient? a, double t)` | 从另一份渐变插值到当前渐变。 |
| `Gradient? lerpTo(Gradient? b, double t)` | 从当前渐变插值到另一份渐变。 |
| `static LinearGradient? lerp(LinearGradient? a, LinearGradient? b, double t)` | 两个 `LinearGradient` 间插值；null 端按 CSS 口径向透明版渐隐 （`scale` 折算 alpha），色数不等时不逐段插值、中点切换。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## Outline {#outline}

轮廓描边，聚合宽度、颜色、渐变、偏移与扩散方式。 默认向外扩散；调整宽度、颜色与偏移时共享同一条样式过渡。

::: details 展开 Outline 的完整长签名与默认参数
```dart
const Outline({
  double? outlineWidth = 0,
  Color? outlineColor = const Color(0xFF000000),
  BorderStyle outlineStyle = BorderStyle.solid,
  Gradient? gradient,
  double? outlineOffset = 0,
  BorderAlign align = BorderAlign.outside,
})

Outline copyWith({
  double? outlineWidth,
  Color? outlineColor,
  BorderStyle? outlineStyle,
  Object? gradient = _sentinel,
  double? outlineOffset,
  BorderAlign? align,
})

BorderRadius extrudeRadius(
  BorderRadius boxRadius, {
  required double resolvedWidth,
  required double resolvedOffset,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Outline(…)` | 创建。所有字段都有合理默认值，最少声明 `Outline(outlineColor: ..., outlineWidth: ...)`。 |
| `static const Outline zero` | 视觉零值 —— 完全等价"未声明 outline"。 **作用**：`lerp` 在单侧 null 时把 null 替换成 `zero`，让 outlineWidth / outlineColor alpha 都从 0 平滑过渡到目标值（避免硬切）。 |
| `final double? outlineWidth` | 描边宽度。`num`。解析后 `outlineWidth &lt;= 0` 时 paint pipeline 早退 （零开销）。 |
| `final Color? outlineColor` | 描边纯色。直接使用 Color 值。 当 `gradient` 非 null 时被忽略。 |
| `final BorderStyle outlineStyle` | 轮廓线型，默认实线；支持虚线、点线，none 不绘制。 |
| `final Gradient? gradient` | 渐变描边。非 null 时 paint 走 `Paint.shader`，覆盖 `outlineColor`。 典型用法：彩虹 ring / 品牌渐变 focus 高亮。 |
| `final double? outlineOffset` | 描边与 box 边界的距离（CSS `outline-offset` 对应）。`num`。 |
| `final BorderAlign align` | 扩散方式：向内、居中或向外；默认向外，偏移仍按向外为正计算。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `double resolveWidth()` | 消费点解析 `outlineWidth` 到像素。 |
| `double resolveOffset()` | 消费点解析 `outlineOffset` 到像素。未声明时使用 0。 |
| `copyWith(…)` | 副本工厂（手写 copyWith，不依赖 generator）。 |
| `static Outline? lerp(Outline? a, Outline? b, double t)` | 平滑插值。 |
| `extrudeRadius(…)` | 按轮廓中心线调整圆角；向外自适应扩展，向内收缩并限制为非负值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## Transform {#transform}

视觉变换表达式。 用于 `Style(transform: ...)`，支持 CSS transform 便捷构造和点简写 `const .scale(...)` / `const .translate(...)`。内部渲染时会转换为 `Matrix4`， 并与 `transformOrigin` 或 `origin` 一起组成最终 paint / hit-test 矩阵。

::: details 展开 Transform 的完整长签名与默认参数
```dart
const Transform.matrix(
  double a,
  double b,
  double c,
  double d,
  double tx,
  double ty, {
  AlignmentGeometry? origin,
})

const Transform.matrix3d(
  double m00,
  double m01,
  double m02,
  double m03,
  double m10,
  double m11,
  double m12,
  double m13,
  double m20,
  double m21,
  double m22,
  double m23,
  double m30,
  double m31,
  double m32,
  double m33, {
  AlignmentGeometry? origin,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Transform.matrix(…)` | 创建 CSS `matrix(a, b, c, d, tx, ty)` 二维矩阵变换。 |
| `Transform.matrix3d(…)` | 创建 CSS `matrix3d(...)` 三维矩阵变换。 |
| `const Transform.identity()` | 创建 identity 变换。 |
| `const Transform.translate(double x, [double? y, double? z])` | 创建 CSS `translate(x[, y[, z]])` 平移变换。 |
| `const Transform.translateX(double x)` | 创建 CSS `translateX(x)` 平移变换。 |
| `const Transform.translateY(double y)` | 创建 CSS `translateY(y)` 平移变换。 |
| `const Transform.translateZ(double z)` | 创建 CSS `translateZ(z)` 平移变换。 |
| `const Transform.translate3d(double x, double y, double z)` | 创建 CSS `translate3d(x, y, z)` 平移变换。 |
| `const Transform.scale(double x, [double? y, double? z])` | 创建 CSS `scale(x[, y[, z]])` 缩放变换。 只传 `x` 时 x/y 轴同缩放；传 `y` 时分别表示 x/y 轴缩放；传 `z` 时 同时写入 Matrix4 的 z 轴缩放分量。需要设置原点时使用 `.alignment(...)` 链式设置。 |
| `const Transform.scaleX(double x)` | 创建 CSS `scaleX(x)` 缩放变换。 |
| `const Transform.scaleY(double y)` | 创建 CSS `scaleY(y)` 缩放变换。 |
| `const Transform.scaleZ(double z)` | 创建 CSS `scaleZ(z)` 缩放变换。 |
| `const Transform.scale3d(double x, double y, double z)` | 创建 CSS `scale3d(x, y, z)` 缩放变换。 |
| `factory Transform.rotate(double radians)` | 创建 CSS `rotate(angle)` / `rotateZ(angle)` 旋转变换，角度单位为弧度。 |
| `factory Transform.rotateX(double radians)` | 创建 CSS `rotateX(angle)` 旋转变换，角度单位为弧度。 |
| `factory Transform.rotateY(double radians)` | 创建 CSS `rotateY(angle)` 旋转变换，角度单位为弧度。 |
| `factory Transform.rotateZ(double radians)` | 创建 CSS `rotateZ(angle)` 旋转变换，角度单位为弧度。 |
| `factory Transform.rotate3d(double x, double y, double z, double radians)` | 创建 CSS `rotate3d(x, y, z, angle)` 旋转变换，角度单位为弧度。 |
| `factory Transform.skew(double xRadians, [double yRadians = 0.0])` | 创建 CSS `skew(xAngle[, yAngle])` 倾斜变换，角度单位为弧度。 |
| `factory Transform.skewX(double radians)` | 创建 CSS `skewX(angle)` 倾斜变换，角度单位为弧度。 |
| `factory Transform.skewY(double radians)` | 创建 CSS `skewY(angle)` 倾斜变换，角度单位为弧度。 |
| `const Transform.perspective(double depth)` | 创建 CSS `perspective(depth)` 透视变换。 |
| `factory Transform.matrix4(Matrix4 matrix, {AlignmentGeometry? origin})` | 从 `Matrix4` 的完整 4x4 分量创建变换。 读取 `Matrix4.storage` 的 16 个分量，避免丢失 3D / perspective 信息。 |
| `final AlignmentGeometry? origin` | 变换原点；未指定时由样式的 `transformOrigin` 或中心点决定。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `Transform alignment(AlignmentGeometry value)` | 创建带新变换原点的副本。 |
| `Matrix4 toMatrix4()` | 转换为 Flutter 绘制矩阵。 |
| `static Transform? lerp(Transform? start, Transform? end, double t)` | 在两个变换间插值。 |
| `bool ==(Object other)` | 比较是否相等。 |
