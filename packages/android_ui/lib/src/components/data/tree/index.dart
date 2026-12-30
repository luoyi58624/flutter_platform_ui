import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip, Tree, TreeController, TreeItem;

import '../../../commons/contrast.dart';
import '../../../commons/ripple.dart';
import '../../feedback/tooltip/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 树。默认整行激活分支，控制器、虚拟化和键盘沿用基础 Tree。
/// 省略的默认字符串标签在鼠标悬停或键盘定位半秒后展示原文；自定义行自行处理。
class const AndroidTree({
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
  final TreeThemeData? themeData,

  /// 在完整 M2 预设上 copyWith，修改视口、行高或溢出策略而不丢失其他默认值。
  final TreeStyle Function(TreeStyle defaults)? styleBuilder,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final defaults = styleFor(context, height: height, themeData: themeData);
    return Tree(
      controller: controller,
      expandIcon: ComponentProvider.of(context).icons.treeExpand,
      event: event,
      builder: builder,
      labelTooltip: _labelTooltip,
      expandOnTap: expandOnTap,
      style: styleBuilder?.call(defaults) ?? defaults,
    );
  }

  // 树行本身负责朗读与触发。气泡盖住相邻行时，移动和点击仍交给真实文件。
  static Widget _labelTooltip(GlobalKey<PopupState> key, String label, Widget child) => Builder(
    builder: (context) => AndroidTooltip(
      popupKey: key,
      triggers: const {},
      transition: Tooltip.previewTransition,
      // 锚点是单行文字；默认行上下各 12，再留 4 的提示间距。
      spacing: 16,
      // 密集列表上用实色隔开下层文件名。已设置的提示主题仍由 AndroidTooltip 解析。
      style: Div.of(context).getVar<TooltipThemeData>(Tokens.tooltip)?.style == null
          ? const .new(bgColor: .new(0xff616161), maxWidth: 336)
          : null,
      message: label,
      child: child,
    ),
  );

  /// 在已有配色作用域内解析 M2 外观，供基础树或其他组合复用。
  static TreeStyle styleFor(BuildContext context, {double? height, TreeThemeData? themeData}) =>
      _SkinTree.styleFor(context, height: height, themeData: themeData);
}
