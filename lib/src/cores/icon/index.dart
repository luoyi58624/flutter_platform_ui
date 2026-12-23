import '../../official_widgets.dart';

import '../div/icon/engine.dart' show VectorIconData;
import '../div/index.dart' show ElView;
import '../div/style/style.dart' show ElStyle, ElTextOptions;
import 'loader.dart' show IconLoader;

/// 字体图标、[ElIcon.iconify] 名称图标或 [ElIcon.svg] 内联矢量图标。
///
/// 图标占用居中的正方形，尺寸和颜色通过 iconSize / iconColor 独立继承。
/// 默认不随系统文字缩放。旋转动画可由 `LoadingWidget` 提供。
class ElIcon extends StatelessWidget {
  /// 绘制字体图标，例如 `ElIcon(Icons.home)`。传 null 仅保留尺寸。
  const ElIcon(
    this.child, {
    super.key,
    this.size,
    this.color,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.fontWeight,
    this.textDirection,
    this.applyTextScaling = false,
    this.style,
  }) : name = null,
       svgSource = null,
       loader = null,
       placeholder = null,
       error = null,
       matchTextDirection = false,
       assert(size == null || (size >= 0 && size < double.infinity)),
       assert(fill == null || (fill >= 0 && fill <= 1)),
       assert(weight == null || (weight > 0 && weight < double.infinity)),
       assert(grade == null || (grade > double.negativeInfinity && grade < double.infinity)),
       assert(opticalSize == null || (opticalSize > 0 && opticalSize < double.infinity));

  /// 按 `图标集:图标名` 加载图标，例如 `const ElIcon.iconify('mdi:home')`。
  /// 未指定 [loader] 时，优先复用 el_gen:icons 打包的同名图标。
  const ElIcon.iconify(
    String this.name, {
    super.key,
    this.size,
    this.color,
    this.textDirection,
    this.matchTextDirection = false,
    this.applyTextScaling = false,
    this.style,
    this.placeholder,
    this.error,
    this.loader,
  }) : svgSource = null,
       child = null,
       fill = null,
       weight = null,
       grade = null,
       opticalSize = null,
       fontWeight = null,
       assert(size == null || (size >= 0 && size < double.infinity));

  /// 直接绘制完整的 `<svg>…</svg>` 字符串，不查询图标包或请求 Iconify。
  /// 使用 `currentColor` 跟随图标色；固定颜色按原稿绘制。
  const ElIcon.svg(
    String this.svgSource, {
    super.key,
    this.size,
    this.color,
    this.textDirection,
    this.matchTextDirection = false,
    this.applyTextScaling = false,
    this.style,
    this.placeholder,
    this.error,
  }) : name = null,
       loader = null,
       child = null,
       fill = null,
       weight = null,
       grade = null,
       opticalSize = null,
       fontWeight = null,
       assert(size == null || (size >= 0 && size < double.infinity));

  /// 字体字形，仅默认构造使用。
  final IconData? child;

  /// Iconify 名称，仅 [ElIcon.iconify] 使用。
  final String? name;

  /// 内联 SVG 源码，仅 [ElIcon.svg] 使用。
  final String? svgSource;

  /// 接收去除首尾空白的合法名称，返回完整 SVG。适合需要鉴权或自定义协议的后端。
  /// 指定后不参与静态打包，不查询默认资源，失败时显示 [error]，不回退到公共服务。
  /// 相同函数和名称共享请求与内存缓存，建议使用稳定的函数引用。
  final Future<String> Function(String name)? loader;

  /// 矢量图标加载中的占位组件，默认留空。
  final Widget? placeholder;

  /// 名称无效、下载或解析失败时显示的组件，默认留空。
  final Widget? error;

  /// 图标正方形的边长，缺省继承 iconSize，父级约束仍可限制最终尺寸。
  final double? size;

  /// 图标颜色，缺省继承独立的图标色通道。彩色 SVG 保留自身配色。
  final Color? color;

  /// 可变图标字体的填充程度，范围为 0 到 1。
  final double? fill;

  /// 可变图标字体的 wght 轴，必须大于 0。
  final double? weight;

  /// 可变图标字体的 GRAD 轴，用于细调笔画粗细。
  final double? grade;

  /// 可变图标字体的 opsz 轴，必须大于 0。
  final double? opticalSize;

  /// 图标字体字重，默认普通字重，不继承正文的粗体。
  final FontWeight? fontWeight;

  /// 覆盖阅读方向；声明了方向性的字体图标在 RTL 下自动镜像。
  final TextDirection? textDirection;

  /// 矢量图标在从右到左的排版中水平镜像。字体图标遵循 [IconData.matchTextDirection]。
  final bool matchTextDirection;

  /// 是否随系统文字缩放，同时调整字形和占位，默认关闭。
  final bool applyTextScaling;

  /// 附加样式（hover 变体等，merge 在图标通道之上）
  final ElStyle? style;

  @override
  Widget build(BuildContext context) {
    final scaler = applyTextScaling
        ? MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling
        : TextScaler.noScaling;
    final source = name ?? svgSource;
    if (source != null) {
      final resolved = ElStyle(
        iconSize: size,
        iconColor: color,
        alignment: .center,
        widthFactor: 1,
        heightFactor: 1,
        direction: textDirection,
      ).merge(style);
      return ElView(
        style: resolved,
        child: VectorIconData(
          svgSource != null ? IconLoader.svg(source.trim()) : IconLoader.iconify(source.trim(), loader: loader),
          pixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? View.maybeOf(context)?.devicePixelRatio ?? 1,
          matchTextDirection: matchTextDirection,
          fallbackDirection: matchTextDirection ? Directionality.maybeOf(context) : null,
          scaler: resolved.textOptions?.textScaler ?? scaler,
          placeholder: placeholder,
          error: error,
        ),
      );
    }
    return ElView(
      style: ElStyle(
        iconSize: size,
        iconColor: color,
        alignment: .center,
        direction: textDirection,
        fontWeight: fontWeight ?? .normal,
        textOptions: ElTextOptions(textScaler: scaler),
        fontVariationSettings: [
          if (fill != null) FontVariation('FILL', fill!),
          if (weight != null) FontVariation('wght', weight!),
          if (grade != null) FontVariation('GRAD', grade!),
          if (opticalSize != null) FontVariation('opsz', opticalSize!),
        ],
      ).merge(style),
      child: child ?? const IconData(0x20),
    );
  }
}

/// 当前组件预设的通用图标，通过 `ElComponentProvider.of(context).icons` 读取。
///
/// 返回 `IconData` 或 `ElIcon`，可直接传给按钮或 `ElView.child`，无需再包装。
abstract class ElPlatformIcons {
  const ElPlatformIcons();

  /// 返回上一页。
  Object get back;

  /// 前往下一层，例如列表行尾的导航箭头。
  Object get forward;

  /// 关闭当前窗口、面板或弹层。
  Object get close;

  /// 打开导航菜单或抽屉。
  Object get menu;

  /// 显示更多操作。
  Object get more;

  /// 搜索内容。
  Object get search;

  /// 新增一项。
  Object get add;

  /// 确认操作或标记已选项。
  Object get check;

  /// 展开折叠内容或打开下拉菜单。
  Object get expand;

  /// 收起展开的内容。
  Object get collapse;
}
