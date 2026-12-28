import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip, Tree, TreeController, TreeItem;

import '../../commons/contrast.dart';
import '../../theme.dart';
import '../basic/icon.dart';
import '../feedback/tooltip.dart';

/// 树的共享缩进和行外观；不持有节点或选择状态。
@immutable
class M2TreeThemeData {
  const M2TreeThemeData({this.indent, this.rowStyle})
    : assert(indent == null || indent >= 0 && indent < double.infinity);

  /// 层级缩进，默认 20。
  final double? indent;

  /// 覆盖默认行文字与交互状态样式。
  final Style? rowStyle;

  /// 按字段合并，行样式逐属性覆盖。
  M2TreeThemeData merge(M2TreeThemeData? other) => other == null
      ? this
      : M2TreeThemeData(indent: other.indent ?? indent, rowStyle: rowStyle?.merge(other.rowStyle) ?? other.rowStyle);
}

/// Material 2 树。默认整行激活分支，控制器、虚拟化和键盘沿用基础 Tree。
/// 省略的默认字符串标签在鼠标悬停或键盘定位半秒后展示原文；自定义行自行处理。
class const M2Tree({
  super.key,

  /// 长期持有的基础树控制器，先卸载视图再释放。
  required final TreeController controller,

  /// 视口高度；省略时由内容与父级上限决定。
  final double? height,

  /// 基础交互回调，程序控制器命令不作为用户事件重复发出。
  final TreeEvent event = const TreeEvent(),

  /// 自定义行内容，在节点样式作用域内构建。
  final Widget? Function(BuildContext context, TreeItem node)? builder,

  /// 默认为整行单击展开；关闭后只由箭头/双击/键盘展开。
  final bool expandOnTap = true,

  /// 共享主题之后的局部外观。
  final M2TreeThemeData? themeData,

  /// 在完整 M2 预设上 copyWith，修改视口、行高或溢出策略而不丢失其他默认值。
  final TreeStyle Function(TreeStyle defaults)? styleBuilder,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final defaults = styleFor(context, height: height, themeData: themeData);
    return Tree(
      controller: controller,
      expandIcon: M2PlatformIcons.resolve(context).treeExpand,
      event: event,
      builder: builder,
      labelTooltip: _labelTooltip,
      expandOnTap: expandOnTap,
      style: styleBuilder?.call(defaults) ?? defaults,
    );
  });

  // 树行本身负责朗读与触发。气泡盖住相邻行时，移动和点击仍交给真实文件。
  static Widget _labelTooltip(GlobalKey<PopupState> key, String label, Widget child) => Builder(
    builder: (context) => M2Tooltip(
      popupKey: key,
      triggers: const {},
      transition: Tooltip.previewTransition,
      // 锚点是单行文字；默认行上下各 12，再留 4 的提示间距。
      spacing: 16,
      // 密集列表上用实色隔开下层文件名。已设置的提示主题仍由 M2Tooltip 解析。
      style: Div.of(context).getVar<Style>(M2Tooltip) == null
          ? const .new(bgColor: .new(0xff616161), maxWidth: 336)
          : null,
      message: label,
      child: child,
    ),
  );

  /// 在已有配色作用域内解析 M2 外观，供基础树或其他组合复用。
  static TreeStyle styleFor(BuildContext context, {double? height, M2TreeThemeData? themeData}) {
    final vars = Div.of(context);
    final theme = (vars.getVar<M2TreeThemeData>(M2TreeThemeData) ?? const M2TreeThemeData()).merge(themeData);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final ink = vars.currentColor;
    final accent = vars.primary;
    final muted = ink.withValues(alpha: .38);
    // 只在解析树预设时计算一次。以最浓的按下底色校正，悬停时文字不跳色。
    final pressed = accent.withValues(alpha: .20);
    final selected = M2Contrast.readableInk(accent, Color.alphaBlend(pressed, vars.currentBgColor));
    return TreeStyle(
      height: height,
      rowHeight: scaler.scale(24) + 24,
      indent: theme.indent ?? 20,
      // 窄目录中要能区分相同前缀的项目文件，而不只露出两三个字母。
      labelReserve: scaler.scale(16) * 6,
      rowPadding: EdgeInsetsDirectional.only(start: 8, end: 16),
      // 整棵树只有一个键盘落点。不要给每个节点挂 onFocusVisible，避免 Tab 依次停在所有可见行。
      tree: Style(
        fontSize: 16,
        lineHeight: 1.5,
        iconSize: 24,
        iconColor: ink.withValues(alpha: .60),
        borderRadius: .circular(6),
        onFocusVisible: Style(outline: Outline(outlineWidth: 2, outlineColor: selected)),
      ),
      row: Style(
        color: ink,
        iconColor: ink.withValues(alpha: .60),
        textOverflow: .ellipsis,
        cursor: SystemMouseCursors.click,
        borderRadius: .circular(6),
        onHover: Style(bgColor: ink.withValues(alpha: .04)),
        onTap: Style(bgColor: ink.withValues(alpha: .12)),
        onDisabled: Style(color: muted, iconColor: muted, opacity: 1, cursor: SystemMouseCursors.forbidden),
        onSelected: Style(
          color: selected,
          iconColor: selected,
          fontWeight: .w500,
          bgColor: accent.withValues(alpha: .08),
          onHover: Style(bgColor: accent.withValues(alpha: .12)),
          onTap: Style(bgColor: pressed),
        ),
      ).merge(theme.rowStyle),
      expand: Style(
        width: 40,
        height: 40,
        iconSize: 20,
        color: ink.withValues(alpha: .60),
        borderRadius: .circular(20),
        onHover: Style(bgColor: ink.withValues(alpha: .06)),
        onTap: Style(bgColor: ink.withValues(alpha: .12)),
        onSelected: Style(color: selected),
        onDisabled: Style(color: muted),
      ),
    );
  }
}
