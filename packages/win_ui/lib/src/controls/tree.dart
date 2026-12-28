import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show Tree, TreeController, TreeItem, Tooltip;
import 'package:core_widgets/cores.dart' show PopupState;
import 'package:core_widgets/event.dart' show TreeEvent;
import 'package:core_widgets/style.dart' as core show Style, TreeStyle;
import 'package:core_widgets/flutter_widgets.dart';

import 'scroll_frame.dart';
import 'skin.dart';

/// 资源管理器式的目录树。单击选择，箭头或双击展开；键盘、双轴虚拟列表由基础树控制。
/// [controller] 由调用方持有。窄窗中的省略标签自动显示提示，不为每行常驻浮层。
class const WinTree({
  super.key,
  required final base.TreeController controller,
  final TreeEvent event = const TreeEvent(),
  final bool expandOnTap = false,
  final bool active = true,
  final double rowHeight = 24,
  final double indent = 16,
  final Widget? Function(BuildContext, base.TreeItem)? builder,
  final core.Style? rowStyle,
}) extends StatelessWidget {
  static Widget _tooltip(GlobalKey<PopupState> key, String text, Widget child) => base.Tooltip(
    popupKey: key,
    message: text,
    triggers: const {},
    transition: base.Tooltip.previewTransition,
    arrow: false,
    style: const .new(borderRadius: .zero, fontSize: 12),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final selected = Color(skin.dark ? (active ? 0xff274c69 : 0xff414141) : (active ? 0xffcce8ff : 0xffe5e5e5));
    final hover = Color(skin.dark ? 0xff343e47 : 0xffe5f3ff);
    final line = math.max(rowHeight, scaler.scale(13) * 1.38 + 4);
    return WinScrollFrame(
      verticalStep: line,
      child: base.Tree(
        controller: controller,
        immediateTap: true,
        event: event,
        builder: builder,
        expandOnTap: expandOnTap,
        labelTooltip: _tooltip,
        style: core.TreeStyle(
          rowHeight: line,
          indent: indent,
          labelReserve: scaler.scale(12) * 5,
          rowPadding: const EdgeInsetsDirectional.only(start: 4, end: 6),
          tree: core.Style(fontSize: 12, lineHeight: 1.38, color: skin.ink, iconColor: skin.ink, iconSize: 16),
          row: core.Style(
            options: skin.aero ? null : const .new(snapDecoration: true, isAntiAlias: false),
            textOverflow: .ellipsis,
            color: skin.ink,
            iconSize: 16,
            cursor: SystemMouseCursors.basic,
            borderRadius: skin.aero ? BorderRadius.circular(3) : null,
            onHover: core.Style(bgColor: hover),
            onSelected: core.Style(
              bgColor: selected,
              onHover: core.Style(bgColor: Color(skin.dark ? 0xff355d7e : 0xffb8ddfb)),
            ),
            onDisabled: core.Style(color: skin.muted, opacity: .6),
          ).merge(rowStyle),
          expand: core.Style(
            width: 18,
            height: 20,
            iconSize: 10,
            color: skin.muted,
            onHover: core.Style(color: skin.accent),
            onSelected: core.Style(color: skin.ink),
          ),
        ),
      ),
    );
  }
}
