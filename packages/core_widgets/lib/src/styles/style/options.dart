part of 'style.dart';

/// 当前视图的局部渲染选项，不参与变体和过渡。
@ElModelGenerator.copy()
@immutable
class StyleOptions with _$StyleOptions {
  /// 合并时未声明的字段保留原值。
  const StyleOptions({
    this.pixelSnap,
    this.snapDecoration,
    this.physicalPixels,
    this.repaintBoundary,
    this.isAntiAlias,
    this.filterQuality,
    this.transformHitTests,
    this.ignoreSemantics,
  });

  /// 重绘时将盒子四边对齐到物理像素，默认关闭。
  ///
  /// 在 Windows 125% 等分数缩放下，如果移动菜单或弹窗后细边框发虚、贴边阴影深浅不一，
  /// 可在外框上开启。
  /// 子内容跟随左上角平移，布局和文字排版保持不变。边框和阴影的单位由 [physicalPixels] 控制。
  ///
  /// 每次重绘都要沿祖先链换算坐标。避免给长列表逐项开启、给填满父盒的子盒重复开启，
  /// 或用于需要连续平移的动画。旋转、斜切或透视时跳过，复用图层移动时要到下次重绘才重新对齐。
  final bool? pixelSnap;

  /// 仅在重绘时对齐直角底色、边框和轮廓，不平移子内容、命中区或语义。默认关闭。
  ///
  /// 用于列表的悬停与选中面；在多重采样下，即使关闭抗锯齿，分数边界仍可能混色。
  /// 没有绘制装饰的空行不会遍历祖先。带裁剪、变换、圆角或其他复合效果的盒子跳过；
  /// 需要整盒对齐时用 [pixelSnap]，两者同时开启时以 [pixelSnap] 为准。
  final bool? snapDecoration;

  /// 按物理像素声明边框宽度、轮廓宽度与偏移、阴影偏移及扩散和模糊半径，默认关闭。
  ///
  /// 适合桌面菜单的单像素描边、分割线和固定像素的阴影。绘制时按设备像素比换算，
  /// 例如在 125% 缩放下，宽度 1 对应 0.8 逻辑像素。布局、圆角和文字仍使用逻辑像素。
  ///
  /// 装饰需要跟随系统缩放，或已手动除以设备像素比时，保持关闭。额外的变换仍会缩放装饰。
  /// 此选项不对齐盒子位置。若边缘落在两个像素之间，可同时开启 [pixelSnap]。
  final bool? physicalPixels;

  /// 预留独立重绘边界开关，暂未生效。
  final bool? repaintBoundary;

  /// 本盒的纯色/渐变背景、边框与轮廓是否抗锯齿。默认开启，不改变子内容、阴影或裁剪。
  ///
  /// 直角的密集列表可配合 [physicalPixels] 关闭抗锯齿，让相邻色块在光栅化时
  /// 直接分界，不需要逐项 [pixelSnap]，也不移动命中区域。圆角和斜线宜保留默认值。
  final bool? isAntiAlias;

  /// 预留图像采样质量，暂未生效。
  final FilterQuality? filterQuality;

  /// 预留变换命中测试开关，暂未生效。
  final bool? transformHitTests;

  /// 预留忽略语义开关，暂未生效。
  final bool? ignoreSemantics;
}

/// 仅作用于当前文本的高级配置，不继承且不参与状态、断点、入场与关键帧变体。
@ElModelGenerator.copy(merge: false)
@immutable
class TextOptions with _$TextOptions {
  /// 合并非空声明，保留当前未被覆盖的字段。
  TextOptions merge([TextOptions? other]) {
    if (other == null) return this;

    final result = TextOptions(
      locale: other.locale ?? locale,
      textScaler: other.textScaler ?? textScaler,
      strutStyle: other.strutStyle ?? strutStyle,
      textWidthBasis: other.textWidthBasis ?? textWidthBasis,
      textHeightBehavior: other.textHeightBehavior ?? textHeightBehavior,
      leadingDistribution: other.leadingDistribution ?? leadingDistribution,
      textBaseline: other.textBaseline ?? textBaseline,
    );
    return result == this ? this : result;
  }

  /// 创建稀疏配置，未声明的环境参数由当前文本宿主提供。
  const TextOptions({
    this.locale,
    this.textScaler,
    this.strutStyle,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.leadingDistribution,
    this.textBaseline,
  });

  /// 当前段落的字形语言提示，不向后代继承。
  final Locale? locale;

  /// 当前段落的文字缩放规则，不向后代继承。
  final TextScaler? textScaler;

  /// 当前段落的最小行高与基线度量，不向后代继承。
  final StrutStyle? strutStyle;

  /// 当前段落的宽度基准，未声明时使用 parent，不向后代继承。
  final TextWidthBasis? textWidthBasis;

  /// 当前段落首尾行的行高度量规则，不向后代继承。
  final TextHeightBehavior? textHeightBehavior;

  /// 当前文本的行高余量分布，未声明时由文本引擎采用 even。
  final TextLeadingDistribution? leadingDistribution;

  /// 当前文本的字形基线种类。
  final TextBaseline? textBaseline;
}
