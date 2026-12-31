import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupMenu;
import 'package:flutter_hooks/flutter_hooks.dart' show HookBuilder, useRef;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../../../commons/shadow.dart';
import '../card/index.dart';
import '../../data/list_tile/index.dart';
import '../../data/menu/index.dart';
import '../../data/menu_item/index.dart' show AndroidMenuInk;
import '../../overlays/transitions.dart';

part 'm2.dart';
part 'm3.dart';

/// 从顶栏末端向内展开的 Material 更多菜单，自动跟随文字方向和可用空间。
class AndroidMoreButton extends StatelessWidget {
  const AndroidMoreButton({super.key, this.menus, this.builder, this.tooltip, this.child})
    : assert((menus == null) != (builder == null), 'menus 和 builder 只能指定一个');

  /// 标准命令或勾选菜单。激活叶子后自动关闭；空列表不打开。
  /// 仅对需要勾选框的选项声明 `selected`，普通命令省略即可。
  final List<MenuItem>? menus;

  /// 打开时构建菜单内容。菜单项完成操作后可调用 `Popup.of(context).close()` 收起面板。
  final WidgetBuilder? builder;

  /// 默认按钮的提示，未指定时读取 Material 本地化资源。自定义 [child] 自行提供提示。
  final String? tooltip;

  /// 自定义触发区域。省略时显示带波纹的竖向三点按钮。
  final Widget? child;

  static const _edges = EdgeInsets.all(4);

  @override
  Widget build(BuildContext context) => PopupMenu(
    placement: Directionality.of(context) == .rtl ? .bottomStart : .bottomEnd,
    overlapTarget: true,
    // 数据菜单直接从锚点顶边揭示；保留既有自定义内容的 4 像素偏移。
    spacing: builder == null ? 0 : 4,
    viewportPadding: _edges,
    transition: context.useM3 ? AndroidMenuTransitions.popupMenu : _Reveal(panelDrawsShadow: builder == null),
    popupBuilder: builder == null ? null : _buildPanel,
    builder: builder,
    menus: menus,
    menuBuilder: _buildCommands,
    // 默认按钮自身统一处理指针、键盘和读屏激活；自定义触发区域由 Popup 接管。
    triggers: child == null ? const {} : const {.click},
    child:
        child ??
        Builder(
          builder: (context) => IconButton(
            icon: Icons.more_vert,
            tooltip:
                tooltip ?? Localizations.of<MaterialLocalizations>(context, MaterialLocalizations)?.moreButtonTooltip,
            onTap: (_) => context.findAncestorStateOfType<PopupState>()!.toggle(),
          ),
        ),
  );

  /// 顶栏更多菜单与自定义内容使用同一张卡面。普通浮层的海拔提亮不叠加到这里。
  static Widget _buildCommands(BuildContext context, List<MenuItem> items) {
    final vars = Div.of(context);
    final panel = vars.getVar<MenuStyle>(Tokens.menu)?.style?.resolveEnvironment(context);
    final card = !context.useM3 && vars.isDark && panel?.bgColor == null;
    // 长标题或放大文字也不要把顶栏菜单铺成整屏。宿主显式设置的宽度与自定义内容不受影响。
    final autoWidth = panel?.width == null && panel?.minWidth == null && panel?.maxWidth == null;
    return AndroidMenu.popup(
      context,
      items: items,
      viewportPadding: _edges,
      style: .new(
        style: .new(
          maxWidth: autoWidth ? 280 : null,
          bgColor: card ? vars.cardColor : null,
          color: card ? panel?.color ?? vars.textColor : null,
        ),
      ),
    );
  }

  /// 将顶栏的前景和图标按钮高度隔离在菜单之外，卡面的圆角和阴影由展开动画绘制。
  Widget _buildPanel(BuildContext context, Widget child) {
    final theme = Div.of(context);
    final style = Style(
      borderRadius: BorderRadius.zero,
      clipBehavior: .none,
      color: AndroidMenuInk.foreground(context),
      iconColor: theme.iconColor,
      fontSize: 16,
      fontWeight: .w500,
      letterSpacing: .15,
      // 用公共主题替换顶栏的 Android 主题，菜单图标重新读取当前版本的预设。
      vars: {Tokens.iconButton: const IconButtonThemeData(), Tokens.listTile: theme.menuTileStyle},
    );
    return IntrinsicWidth(
      child: AndroidCard(variant: .flat, style: context.useM3 ? _m3Panel(theme, style) : style, child: child),
    );
  }
}
