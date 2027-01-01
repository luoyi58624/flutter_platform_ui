import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../menus/menu/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 追加当前选区的编辑命令。异步操作返回后可检查 selection.isActive 再更新界面。
typedef IosSelectionActionsBuilder = Iterable<MenuItem> Function(BuildContext context, SelectionMenuState selection);

/// 可编辑文本和可选正文共用的触摸反馈。长按使用浮动选区栏，鼠标右键使用带快捷键的纵向菜单。
/// 剪切、复制、粘贴与全选沿用宿主的权限、命令有效期和本地化。
///
/// 只切换当前子树的反馈方式，不改变设备平台或输入方式。
class const IosSelectionStyle({
  /// 在两类菜单后追加单层命令。可根据 selection.canReplace 和 selection.selectedText 决定可用操作。
  final IosSelectionActionsBuilder? additionalActions,
}) extends SelectionStyle {
  this : super(feedbackPlatform: .iOS);

  @override
  SelectionMagnifierBuilder get magnifierBuilder => _buildMagnifier;

  /// 采样位置、显隐和命中避让由选区宿主处理，这里只设置镜框及反光。
  static RawMagnifier _buildMagnifier(
    BuildContext context, {
    required Size size,
    required Offset focalPointOffset,
    required double opacity,
  }) {
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final appearance = ControlSkin.of(context).liquid ? _lens26 : _lens18;
    final reflection = contrast ? null : appearance.reflection;
    return .new(
      size: size,
      focalPointOffset: focalPointOffset,
      clipBehavior: .antiAlias,
      decoration: .new(
        opacity: opacity,
        shape: StadiumBorder(
          side: .new(color: Div.of(context).primary, width: contrast ? 3 : appearance.width),
        ),
        shadows: const [.new(color: .new(0x24001133), blurRadius: 11, offset: .new(0, 3), blurStyle: .outer)],
      ),
      child: reflection == null ? null : Div(style: reflection),
    );
  }

  @override
  SelectionMenuBuilder get floatingToolbarBuilder => _buildMenu;

  @override
  SelectionMenuBuilder get contextMenuBuilder => _buildMenu;

  /// 每轮按当前选区生成命令，不缓存上次选中文字。复用宿主的锚点、避让和失效处理。
  Widget _buildMenu(BuildContext context, SelectionMenuState state) {
    if (!state.isActive) return const SizedBox.shrink();
    final items = SelectionMenus.items(context, state, trailing: additionalActions?.call(context, state) ?? const []);
    if (state.type == .contextMenu) {
      return SelectionMenuPositioned(
        state: state,
        builder: (context, _) => Menu(items: items, viewportPadding: const .all(8), onClose: state.close),
      );
    }
    return SelectionMenus.toolbarWith(state, items: items);
  }
}

typedef _ToolbarSkin = ({double radius, double inset, double actionRadius, Filter filter});
typedef _LensSkin = ({double width, Style? reflection});

/// iOS 更多面板锚定在箭头旁，只允许直接点按编辑命令。
class IosFloatingToolbarState extends FloatingToolbarState with GlassSurface {
  @override
  bool get needsLens => true;

  @override
  bool get touchSelection => false;

  @override
  Object get moreIcon => const Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m6 3 5 5-5 5" fill="none" stroke="currentColor" '
    'stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    matchTextDirection: true,
  );

  @override
  (Style, Style, MenuStyle) buildDefaultStyle() {
    final (style, actionStyle, _) = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final appearance = skin.liquid ? _ios26 : _ios18;
    final menu = IosMenuState.styleOf(context);
    final panel = menu.style!;
    final ink = Div.of(context).textColor;
    return (
      Style(
        borderRadius: .circular(appearance.radius),
        padding: .all(appearance.inset),
        bgColor: panel.bgColor,
        backdropFilter: contrast ? const .new(blur: 0) : appearance.filter,
        boxShadow: panel.boxShadow,
        color: ink,
        onDark: .new(color: ink, bgColor: panel.bgColor),
      ).merge(style),
      Style(
        color: ink,
        fontSize: 15,
        fontWeight: .w500,
        borderRadius: .circular(appearance.actionRadius),
        onTap: .new(bgColor: ink.withValues(alpha: .12)),
      ).merge(actionStyle),
      menu,
    );
  }
}
