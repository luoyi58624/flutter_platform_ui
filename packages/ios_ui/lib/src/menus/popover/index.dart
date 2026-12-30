import 'package:core_widgets/base_widgets.dart' show PopupBubble, PopupMenu, Tooltip;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart';
import '../../components/skin/glass.dart';

/// 对话框、自定义暂显区域和模态弹出层共用的圆角背景。
///
/// 内容始终裁剪到轮廓内。关闭 [isSurfacePainted] 后只保留圆角裁剪。
class CupertinoPopupSurface extends StatelessWidget {
  /// 传入 [style] 覆盖默认的背景、边缘和阴影。
  const CupertinoPopupSurface({super.key, required this.child, this.isSurfacePainted = true, this.style});

  /// 面板内容。
  final Widget child;

  /// 是否绘制默认材质。高对比度时自动改用实色。
  final bool isSurfacePainted;

  /// 自定义面板样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final high = MediaQuery.highContrastOf(context);
    final background = Color(vars.isDark ? 0xff29292b : 0xfffafafa);
    return Div(
      style: Style(
        color: vars.textColor,
        borderRadius: .circular(modern ? 30 : 14),
        clipBehavior: .antiAlias,
        bgColor: !isSurfacePainted
            ? null
            : high
            ? background
            : background.withValues(alpha: modern ? .8 : .94),
        backdropFilter: !isSurfacePainted || high ? null : GlassSurface.fallback,
        boxShadow: isSurfacePainted && modern && !high ? GlassSurface.reflections : null,
      ).merge(style),
      child: child,
    );
  }
}

/// 锚定到指定组件的小面板。适合颜色、筛选或局部表单；菜单命令建议使用 CupertinoMenuButton。
class CupertinoPopover extends StatelessWidget {
  /// [builder] 第二个参数只关闭当前面板，不弹出所在页面。
  const CupertinoPopover({
    super.key,
    required this.child,
    required this.builder,
    this.popupKey,
    this.placement = .bottom,
    this.arrow = true,
    this.triggers = const {.click},
    this.viewportPadding = const .all(12),
    this.padding = const .all(16),
    this.width = 288,
    this.onOpenChanged,
  }) : assert(width > 0 && width < double.infinity);

  /// 定位目标。
  final Widget child;

  /// 面板内容，可在内部直接关闭。
  final Widget Function(BuildContext context, VoidCallback close) builder;

  /// 在自定义键盘操作中可用 currentState?.toggle() 手动切换。
  final GlobalKey<PopupState>? popupKey;

  /// 优先展开的位置，空间不足时自动避让。
  final PopupPlacement placement;

  /// 是否绘制对准目标的箭头。
  final bool arrow;

  /// 默认轻点目标打开。指定空集合时可以自定义触发方式。
  final Set<PopupTrigger> triggers;

  /// 面板到视口的距离、面板内部留白。
  final EdgeInsets viewportPadding, padding;

  /// 首选宽度，仍受可用空间约束。
  final double width;

  /// 开关状态变化。
  final ValueChanged<bool>? onOpenChanged;

  @override
  Widget build(BuildContext context) => PopupMenu(
    popupKey: popupKey,
    placement: placement,
    spacing: arrow ? 12 : 6,
    triggers: triggers,
    viewportPadding: viewportPadding,
    onOpenChanged: onOpenChanged,
    transition: MediaQuery.disableAnimationsOf(context) ? null : const .connected(),
    popupBuilder: _surface,
    builder: (context) => SizedBox(
      width: width,
      child: Scroll(primary: false, padding: padding, children: [builder(context, () => Popup.of(context).close())]),
    ),
    child: child,
  );

  /// 带箭头时由同一路径填充面板与箭头，避免接缝处叠出两层半透明色。
  Widget _surface(BuildContext context, Widget child) {
    if (!arrow) return CupertinoPopupSurface(child: child);
    final modern = CupertinoComponents.of(context).version == .ios26;
    final dark = Div.of(context).isDark;
    final high = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(modern ? 24 : 14);
    final surface = Color(dark ? 0xff303033 : 0xfffafafa);
    return PopupBubble(
      color: high ? surface : surface.withValues(alpha: modern ? .96 : .98),
      radius: radius,
      size: 9,
      inset: 30,
      shadows: const [.new(color: .new(0x3200001a), blurRadius: 24, offset: .new(0, 6))],
      child: CupertinoPopupSurface(
        isSurfacePainted: false,
        style: .new(borderRadius: radius),
        child: child,
      ),
    );
  }
}

/// 短提示。默认长按或悬停显示，字符串同时提供读屏提示。
class CupertinoTooltip extends StatelessWidget {
  /// [triggers] 设为空时，仅通过 [popupKey] 控制。
  const CupertinoTooltip({
    super.key,
    required this.message,
    required this.child,
    this.popupKey,
    this.placement = .top,
    this.triggers = const {.hover, .longPress},
    this.style,
  });

  /// 无交互的文字说明和目标组件。
  final String message;
  final Widget child;

  /// 手动开关、触发方式及首选位置。
  final GlobalKey<PopupState>? popupKey;
  final Set<PopupTrigger> triggers;
  final PopupPlacement placement;

  /// 局部提示样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final high = MediaQuery.highContrastOf(context);
    return Tooltip(
      message: message,
      popupKey: popupKey,
      placement: placement,
      triggers: triggers,
      arrow: !modern,
      transition: MediaQuery.disableAnimationsOf(context) ? null : Tooltip.fadeTransition,
      style: Style(
        padding: const .symmetric(horizontal: 13, vertical: 8),
        maxWidth: 268,
        borderRadius: .circular(modern ? 18 : 8),
        fontSize: 14,
        fontWeight: .w500,
        lineHeight: 1.3,
        bgColor: high ? vars.textColor : vars.textColor.withValues(alpha: .88),
        color: vars.bgColor,
        backdropFilter: modern && !high ? GlassSurface.fallback : null,
        boxShadow: modern && !high ? GlassSurface.reflections : null,
      ).merge(style),
      child: child,
    );
  }
}
