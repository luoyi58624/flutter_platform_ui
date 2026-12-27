import 'dart:math' as math;

import 'package:material2_ui/src/core.dart'
    show Div, MenuItem, MenuStyle, Popup, PopupState, PopupTransition, Style, TokenExt;
import 'package:core_widgets/base_widgets.dart' show PopupMenu;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart' show HookBuilder, useRef;
import 'package:material_ui/material_ui.dart' show Icons, MaterialLocalizations;

import '../commons/shadow.dart';
import '../components/basic/card.dart';
import '../components/basic/icon_button.dart';
import '../components/data/list_tile.dart';
import '../components/data/menu.dart';
import '../components/data/menu_item.dart' show M2MenuInk;
import '../theme.dart';

/// 从顶栏末端向内展开的 Material 2 更多菜单，自动跟随文字方向和可用空间。
class M2MoreButton extends StatelessWidget {
  const M2MoreButton({super.key, this.menus, this.builder, this.tooltip, this.child})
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
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildMenu);

  Widget _buildMenu(BuildContext context) => PopupMenu(
    placement: Directionality.of(context) == .rtl ? .bottomStart : .bottomEnd,
    overlapTarget: true,
    // 数据菜单直接从锚点顶边揭示；保留既有自定义内容的 4 像素偏移。
    spacing: builder == null ? 0 : 4,
    viewportPadding: _edges,
    transition: _Reveal(panelDrawsShadow: builder == null),
    popupBuilder: builder == null ? null : _buildPanel,
    builder: builder,
    menus: menus,
    menuBuilder: _buildCommands,
    // 默认按钮自身统一处理指针、键盘和读屏激活；自定义触发区域由 Popup 接管。
    triggers: child == null ? const {} : const {.click},
    child:
        child ??
        Builder(
          builder: (context) => M2IconButton(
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
    M2MenuThemeData? card;
    if (vars.isDark) {
      // 显式换底时必须让菜单按合成后的颜色选字色，不能把深色主题的白字压上去。
      final panel = vars.getVar<MenuStyle>(M2Menu)?.style?.resolveEnvironment(context);
      final theme = (vars.getVar<M2MenuThemeData>(M2MenuThemeData) ?? const M2MenuThemeData()).merge(
        panel?.vars?[M2MenuThemeData] as M2MenuThemeData?,
      );
      if (panel?.bgColor == null && theme.bgColor == null) {
        card = .new(bgColor: vars.cardColor, color: theme.color ?? vars.textColor);
      }
    }
    return M2Menu.popup(context, items: items, viewportPadding: _edges, themeData: card);
  }

  /// 将顶栏的前景和图标按钮高度隔离在菜单之外，卡面的圆角和阴影由展开动画绘制。
  Widget _buildPanel(BuildContext context, Widget child) {
    final theme = Div.of(context);
    final style = Style(
      borderRadius: BorderRadius.zero,
      clipBehavior: .none,
      color: M2MenuInk.foreground(theme),
      iconColor: theme.iconColor,
      fontFamily: 'Roboto',
      fontFamilyFallback: M2MenuInk.fallback(theme),
      fontSize: 16,
      fontWeight: .w500,
      letterSpacing: .15,
      vars: {M2IconButton: const Style(), M2ListTile: theme.menuTileStyle},
    );
    return IntrinsicWidth(
      child: M2Card(
        variant: .flat,
        style: style,
        child: DefaultTextStyle.merge(
          style: Style.toTextStyle(style),
          child: IconTheme.merge(
            data: IconThemeData(color: theme.iconColor),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 动画时钟由 Popup 管理，不为菜单另建控制器。
class _Reveal extends PopupTransition {
  const _Reveal({required this.panelDrawsShadow})
    : super(duration: const Duration(milliseconds: 250), reverseDuration: const Duration(milliseconds: 300));

  final bool panelDrawsShadow;

  static double _fade(double t) => (1 - math.cos(math.pi * t)) / 2;

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) => HookBuilder(
    builder: (context) {
      // 前 100ms 淡入，提前关闭时在最后一次实际展开的位置淡出。
      final opened = useRef(0.0);
      if (animation.isForwardOrCompleted) opened.value = animation.value;
      final t = opened.value;
      // 展开完毕后数据菜单使用面板自身的圆角和投影，外层不再裁剪或叠加第二层阴影。
      final revealed = panelDrawsShadow && t == 1;
      final alpha = _fade((t / .4).clamp(0.0, 1.0));
      final opacity = t == 0 ? 0.0 : alpha * _fade((animation.value / t).clamp(0.0, 1.0));
      final geometry = Popup.watch(context)?.geometry;
      final start = geometry == null ? Rect.zero : geometry.anchorRect.shift(-geometry.panelRect.topLeft);
      final end = Offset.zero & (geometry?.panelRect.size ?? Size.zero);
      final x = const Cubic(0, 0, .2, 1).transform(t);
      final y = Curves.fastOutSlowIn.transform(t);
      final clip = Rect.fromLTRB(
        start.left * (1 - x),
        start.top * (1 - y),
        start.right + (end.right - start.right) * x,
        start.bottom + (end.bottom - start.bottom) * y,
      );
      // 测量前后保持同一棵内容子树，移动正文而非缩放文字。阴影放在裁剪区域外。
      return Opacity(
        opacity: opacity,
        child: Stack(
          clipBehavior: .none,
          fit: .passthrough,
          children: [
            Positioned.fromRect(
              rect: clip,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: revealed ? null : M2Shadow.scale(M2Shadow.menu, y),
                ),
              ),
            ),
            ClipRRect(
              clipBehavior: revealed ? .none : .antiAlias,
              clipper: _SurfaceClipper(geometry == null ? null : clip),
              child: Transform.translate(offset: clip.center - end.center, child: child),
            ),
          ],
        ),
      );
    },
  );
}

class _SurfaceClipper extends CustomClipper<RRect> {
  const _SurfaceClipper(this.rect);

  final Rect? rect;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(rect ?? (Offset.zero & size), const Radius.circular(4));

  @override
  bool shouldReclip(_SurfaceClipper oldClipper) => rect != oldClipper.rect;
}
