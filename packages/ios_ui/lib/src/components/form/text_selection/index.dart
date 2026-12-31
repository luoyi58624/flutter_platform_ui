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
typedef CupertinoSelectionActionsBuilder = Iterable<CupertinoMenuItem> Function(
  BuildContext context,
  SelectionMenuState selection,
);

/// 可编辑文本和可选正文共用的触摸反馈。长按使用浮动选区栏，鼠标右键使用带快捷键的纵向菜单。
/// 剪切、复制、粘贴与全选沿用宿主的权限、命令有效期和本地化。
class CupertinoSelectionStyle extends SelectionStyle {
  /// 只切换当前子树的反馈方式，不改变设备平台或输入方式。
  const CupertinoSelectionStyle({this.additionalActions}) : super(feedbackPlatform: .iOS);

  /// 在两类菜单后追加单层命令。可根据 selection.canReplace 和 selection.selectedText 决定可用操作。
  final CupertinoSelectionActionsBuilder? additionalActions;

  @override
  SelectionMagnifierBuilder get magnifierBuilder => CupertinoMagnifier._forSelection;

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
        builder: (context, _) =>
            CupertinoMenuPanel.build(context, items, viewportPadding: const .all(8), onClose: state.close),
      );
    }
    return SelectionMenus.toolbarWith(
      state,
      items: items,
      builder: (context, items, {required isAbove}) => CupertinoTextSelectionToolbar(items: items, isAbove: isAbove),
    );
  }
}

/// iOS 选区浮动工具栏。由 [CupertinoSelectionStyle] 自动安装，也可用于自定义选区布局。
/// 空间不足时收起尾部命令。编辑命令需要直接点击，不把栏外松手投影到剪切或粘贴。
class CupertinoTextSelectionToolbar extends StatefulWidget {
  /// [items] 可以使用 [CupertinoMenuItem] 声明标题和回调。
  const CupertinoTextSelectionToolbar({
    super.key,
    required this.items,
    this.isAbove = true,
    this.style,
    this.actionStyle,
  });

  /// 单层命令，禁用或没有回调的操作不可执行。
  final List<MenuItem> items;

  /// 工具栏是否在选区上方，影响更多面板的展开方向。
  final bool isAbove;

  /// 面板和命令的外观。
  final Style? style, actionStyle;

  @override
  State<CupertinoTextSelectionToolbar> createState() => _ToolbarState();
}

typedef _ToolbarSkin = ({double radius, double inset, double actionRadius, Filter filter});
typedef _LensSkin = ({double width, Style? reflection});

class _ToolbarState extends State<CupertinoTextSelectionToolbar> with GlassSurface {
  @override
  bool get needsLens => true;

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final appearance = skin.liquid ? _ios26 : _ios18;
    final menu = CupertinoMenuPanel.styleOf(context);
    final panel = menu.style!;
    final ink = Div.of(context).textColor;
    return FloatingToolbar(
      items: widget.items,
      isAbove: widget.isAbove,
      interaction: .anchored,
      overflowStyle: menu,
      moreIcon: const Icon.svg(
        '<svg viewBox="0 0 16 16"><path d="m6 3 5 5-5 5" fill="none" stroke="currentColor" '
        'stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        matchTextDirection: true,
      ),
      style: Style(
        borderRadius: .circular(appearance.radius),
        padding: .all(appearance.inset),
        bgColor: panel.bgColor,
        backdropFilter: contrast ? const .new(blur: 0) : appearance.filter,
        boxShadow: panel.boxShadow,
        color: ink,
        onDark: .new(color: ink, bgColor: panel.bgColor),
      ).merge(widget.style),
      actionStyle: Style(
        color: ink,
        fontSize: 15,
        fontWeight: .w500,
        borderRadius: .circular(appearance.actionRadius),
        onTap: .new(bgColor: ink.withValues(alpha: .12)),
      ).merge(widget.actionStyle),
    );
  }
}

/// 采样下方真实内容的镜框。选区宿主负责跟手、边缘避让和淡入淡出，无需手动定位。
/// 单独使用时将镜框置于要放大的内容上方，用 [focalPointOffset] 指向采样位置。
class CupertinoMagnifier extends StatelessWidget {
  /// 默认平移显示文字。可通过 [magnificationScale] 放大。
  const CupertinoMagnifier({
    super.key,
    this.size = const .new(80, 47.5),
    this.focalPointOffset = .zero,
    this.magnificationScale = 1,
    this.opacity = 1,
    this.child,
  }) : assert(magnificationScale > 0 && magnificationScale < double.infinity),
       assert(opacity >= 0 && opacity <= 1);

  /// 镜框大小，与文字命中区域无关。
  final Size size;

  /// 采样中心相对镜框中心的偏移。
  final Offset focalPointOffset;

  /// 放大倍数，默认显示原始字形。
  final double magnificationScale;

  /// 镜框和采样结果的不透明度。
  final double opacity;

  /// 叠在镜面上的辅助标记。
  final Widget? child;

  static Widget _forSelection(
    BuildContext context, {
    required Size size,
    required Offset focalPointOffset,
    required double opacity,
  }) => CupertinoMagnifier(size: size, focalPointOffset: focalPointOffset, opacity: opacity);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) == true;
    final tint = Div.of(context).primary;
    final appearance = skin.liquid ? _lens26 : _lens18;
    final reflection = contrast ? null : appearance.reflection;
    final shape = StadiumBorder(
      side: .new(color: tint, width: contrast ? 3 : appearance.width),
    );
    return IgnorePointer(
      child: RawMagnifier(
        size: size,
        focalPointOffset: focalPointOffset,
        magnificationScale: magnificationScale,
        clipBehavior: .antiAlias,
        decoration: .new(
          opacity: opacity,
          shape: shape,
          shadows: const [.new(color: .new(0x24001133), blurRadius: 11, offset: .new(0, 3), blurStyle: .outer)],
        ),
        child: reflection == null ? child : Div(style: reflection, child: child),
      ),
    );
  }
}
