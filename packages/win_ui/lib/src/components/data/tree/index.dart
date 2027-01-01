import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TreeState, Tokens, TreeThemeData, Tooltip;
import 'package:core_widgets/cores.dart' show PopupState, StyleContext;
import 'package:core_widgets/style.dart' show Style, TreeStyle;
import 'package:core_widgets/flutter_widgets.dart';

import '../../layout/scroll_frame/index.dart';
import '../../skin/index.dart';

part 'theme.dart';

/// 资源管理器式目录树：首击选中、双击展开，共用树的焦点与虚拟行。
class WinTreeState extends TreeState {
  @override
  bool get immediateTap => widget.immediateTap ?? true;

  @override
  Widget Function(GlobalKey<PopupState>, String, Widget) get labelTooltip => _tooltip;

  static Widget _tooltip(GlobalKey<PopupState> key, String text, Widget child) => Tooltip(
    popupKey: key,
    message: text,
    triggers: const {},
    transition: Tooltip.previewTransition,
    arrow: false,
    style: const .new(borderRadius: .zero, fontSize: 12),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final tree = super.build(context);
    return WinScrollFrame(verticalStep: style.rowHeight, child: tree);
  }

  @override
  TreeStyle buildDefaultStyle() {
    final theme = const WinTreeThemeData().merge(StyleContext(context).getVar<TreeThemeData>(Tokens.tree));
    final active = theme.active ?? true;
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final selected = Color(skin.dark ? (active ? 0xff274c69 : 0xff414141) : (active ? 0xffcce8ff : 0xffe5e5e5));
    final hover = Color(skin.dark ? 0xff343e47 : 0xffe5f3ff);
    final line = math.max(theme.rowHeight ?? 24.0, scaler.scale(13) * 1.38 + 4);
    return .new(
      rowHeight: line,
      indent: theme.indent ?? 16,
      labelReserve: scaler.scale(12) * 5,
      rowPadding: const EdgeInsetsDirectional.only(start: 4, end: 6),
      tree: .new(fontSize: 12, lineHeight: 1.38, color: skin.ink, iconColor: skin.ink, iconSize: 16),
      row: Style(
        options: skin.edges.tree,
        textOverflow: .ellipsis,
        color: skin.ink,
        iconSize: 16,
        cursor: SystemMouseCursors.basic,
        borderRadius: skin.edges.control,
        onHover: .new(bgColor: hover),
        onSelected: .new(
          bgColor: selected,
          onHover: .new(bgColor: Color(skin.dark ? 0xff355d7e : 0xffb8ddfb)),
        ),
        onDisabled: .new(color: skin.muted, opacity: .6),
      ).merge(theme.rowStyle),
      expand: .new(
        width: 18,
        height: 20,
        iconSize: 10,
        color: skin.muted,
        onHover: .new(color: skin.accent),
        onSelected: .new(color: skin.ink),
      ),
    );
  }
}
