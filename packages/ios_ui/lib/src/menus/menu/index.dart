import 'package:core_widgets/base_widgets.dart' show Button, PopupMenu, TokenExt, ContextMenuState, PopupMenuState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../components/skin/glass.dart';
import '../../components/skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 自带可聚焦触发按钮的下拉菜单，空菜单或显式禁用时不可操作。
///
/// 按钮支持文字、图标或自定义内容。
class const IosMenuButton({
  super.key,

  /// 按钮内容，纯图标按钮应提供 [semanticLabel]。
  required final Object child,

  /// 菜单项。
  required final List<MenuItem> items,
  final String? semanticLabel,

  /// 禁用时关闭正在展示的面板。
  final bool disabled = false,

  /// 优先展开的位置和开关回调。
  final PopupPlacement? placement,
  final ValueChanged<bool>? onOpenChanged,

  /// 只应用到触发按钮。
  final Style? style,
}) extends StatefulWidget {
  @override
  State<IosMenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<IosMenuButton> {
  final _popup = GlobalKey<PopupState>();
  bool get _disabled => widget.disabled || widget.items.isEmpty;

  @override
  void didUpdateWidget(IosMenuButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_disabled && _popup.currentState?.isOpen == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _disabled) _popup.currentState?.close();
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenu(
    popupKey: _popup,
    menus: widget.items,
    placement: widget.placement,
    triggers: const {},
    onOpenChanged: widget.onOpenChanged,
    child: Button(
      semanticLabel: widget.semanticLabel,
      style: widget.style,
      disabled: _disabled,
      onTap: (_) => _popup.currentState?.toggle(),
      child: widget.child,
    ),
  );
}

typedef _MenuSkin = ({double inset, double opacity, double radius, BorderRadius? itemRadius, List<BoxShadow> shadow});

const _shadow = <BoxShadow>[.new(color: .new(0x28000000), blurRadius: 18, offset: .new(0, 5))];

/// 标准和玻璃菜单共享命令、焦点与触屏返回行为。
class IosMenuState extends MenuState {
  @override
  Object get backIcon => widget.backIcon ?? _back;

  @override
  MenuStyle buildDefaultStyle() => styleOf(context).merge(super.buildDefaultStyle());

  /// 弹出菜单、选区右键菜单和收纳面板使用相同的圆角、字号与按压反馈。
  static MenuStyle styleOf(BuildContext context) {
    final appearance = ControlSkin.of(context).liquid ? _ios26 : _ios18;
    final vars = Div.of(context);
    final ink = vars.textColor;
    final surface = Color(vars.isDark ? 0xff28282a : 0xfffafafa);
    final contrast = MediaQuery.highContrastOf(context);
    final pressed = Style(bgColor: ink.withValues(alpha: .12));
    return .new(
      style: .new(
        minWidth: 192,
        maxWidth: 288,
        padding: .all(appearance.inset),
        color: ink,
        iconColor: ink,
        fontSize: 17,
        bgColor: contrast ? surface : surface.withValues(alpha: appearance.opacity),
        clipBehavior: .antiAlias,
        borderRadius: .circular(appearance.radius),
        backdropFilter: contrast ? null : GlassSurface.fallback,
        boxShadow: contrast ? _shadow : appearance.shadow,
      ),
      itemStyle: .new(
        minHeight: 44,
        padding: const .symmetric(horizontal: 14, vertical: 9),
        borderRadius: appearance.itemRadius,
        cursor: SystemMouseCursors.click,
        onTap: pressed,
        onHover: pressed,
        onFocus: pressed,
        onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
      ),
      groupStyle: .new(
        padding: const .fromLTRB(14, 10, 14, 4),
        fontSize: 13,
        fontWeight: .w600,
        color: ink.withValues(alpha: contrast ? .8 : .6),
      ),
      checkIndicator: (
        width: 20,
        build: (_, checked, _) => checked
            ? const Icon.svg(
                '<svg viewBox="0 0 20 20"><path d="m3 10 5 5L17 5" fill="none" stroke="currentColor" '
                'stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/></svg>',
                size: 18,
              )
            : const SizedBox.shrink(),
      ),
      dividerStyle: .new(height: 1, bgColor: ink.withValues(alpha: .16)),
      leadingGap: 10,
      trailingGap: 12,
      submenuIcon: _forward,
    );
  }

  static const _forward = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m5 2 6 6-6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
  static const _back = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m11 2-6 6 6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
}

/// 右键菜单留出安全边距。
class IosContextMenuState extends ContextMenuState {
  @override
  EdgeInsets get viewportPadding => widget.viewportPadding ?? const .all(8);

  @override
  PopupTransition? get defaultTransition => (MediaQuery.disableAnimationsOf(context) ? null : const .connected());
}

/// 默认从锚点的阅读起始侧展开。
class IosPopupMenuState extends PopupMenuState {
  @override
  PopupPlacement get placement => widget.placement ?? .bottomLeading(context);

  @override
  double get spacing => widget.spacing ?? 6;

  @override
  PopupTransition? get defaultTransition => (MediaQuery.disableAnimationsOf(context) ? null : const .connected());
}
