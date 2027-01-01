import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip, TreeState;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../../feedback/tooltip/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 默认整行展开分支，截断的文件名只在定位后显示。
class AndroidTreeState extends TreeState {
  @override
  bool get expandOnTap => widget.expandOnTap ?? true;
  @override
  Widget Function(GlobalKey<PopupState>, String, Widget) get labelTooltip => _labelTooltip;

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

  @override
  TreeStyle buildDefaultStyle() {
    final vars = Div.of(context);
    final theme = vars.getVar<TreeThemeData>(Tokens.tree);
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final ink = vars.currentColor;
    final muted = ink.withValues(alpha: .38);
    final m3 = context.useM3;
    final icon = m3 ? vars.iconColor : ink.withValues(alpha: .60);
    final selection = m3 ? vars._m3Selected() : vars._m2Selected();
    final selected = selection.color!;
    return .new(
      rowHeight: scaler.scale(24) + 24,
      indent: theme?.indent ?? 20,
      // 窄目录中要能区分相同前缀的项目文件，而不只露出两三个字母。
      labelReserve: scaler.scale(16) * 6,
      rowPadding: EdgeInsetsDirectional.only(start: 8, end: 16),
      // 整棵树只有一个键盘落点。不要给每个节点挂 onFocusVisible，避免 Tab 依次停在所有可见行。
      tree: .new(
        fontSize: 16,
        lineHeight: 1.5,
        iconSize: 24,
        iconColor: icon,
        borderRadius: .circular(m3 ? 12 : 6),
        onFocusVisible: .new(outline: .new(outlineWidth: 2, outlineColor: m3 ? vars.primary : selected)),
      ),
      row:
          Style(
                color: ink,
                iconColor: icon,
                textOverflow: .ellipsis,
                cursor: SystemMouseCursors.click,
                borderRadius: .circular(m3 ? 12 : 6),
                onDisabled: .new(color: muted, iconColor: muted, opacity: 1, cursor: SystemMouseCursors.forbidden),
                onSelected: selection,
              )
              .merge(AndroidRippleExt.feedback(ink, hoverOpacity: m3 ? .08 : .04, pressOpacity: m3 ? .10 : .12))
              .merge(theme?.rowStyle),
      expand: Style(
        width: 40,
        height: 40,
        iconSize: 20,
        color: icon,
        borderRadius: .circular(20),
        onSelected: .new(color: selected),
        onDisabled: .new(color: muted),
      ).merge(AndroidRippleExt.feedback(ink, hoverOpacity: m3 ? .08 : .06, pressOpacity: m3 ? .10 : .12)),
    );
  }
}
