import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/style.dart' as core show Style, Border;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 带说明的导航入口。适合“设置”首页这类按列排列的命令，整块只占一个 Tab 落点。
///
/// 由外部决定列宽；高度默认跟随文字换行增长。窄到无法容纳一列文字时先隐藏图标。
class const WinNavigationTile({
  super.key,
  required final String title,
  required final Widget icon,
  required final VoidCallback? onPressed,
  final String? description,
  final FocusNode? focusNode,
  final bool autofocus = false,
  final core.Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final summary = description;
    final edge = Color(skin.dark ? 0xff858585 : 0xffababab);
    final activation = Button.wrapEvent(onTap: onPressed == null ? null : (_) => onPressed!());
    return Div(
      autofocus: autofocus,
      focusNode: focusNode,
      disabled: onPressed == null,
      event: activation,
      semantics: Button.wrapSemantics(
        disabled: onPressed == null,
        label: summary == null ? title : '$title，$summary',
        onTap: activation?.onTap,
      ),
      style: core.Style(
        width: '100%',
        heightFactor: 1,
        alignment: AlignmentDirectional.topStart.resolve(Directionality.of(context)),
        cursor: SystemMouseCursors.basic,
        userSelect: .none,
        border: const core.Border.all(borderColor: Color(0x00000000), borderWidth: 2),
        onHover: core.Style(border: core.Border.all(borderColor: edge, borderWidth: 2)),
        onTap: core.Style(bgColor: Color(skin.dark ? 0xff494949 : 0xffd7d7d7)),
        onDisabled: const core.Style(opacity: .44),
        onFocusVisible: core.Style(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
      ).merge(style),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 218;
            final showIcon = box.maxWidth >= 140;
            return Padding(
              padding: EdgeInsetsDirectional.fromSTEB(compact ? 12 : 24, 20, 12, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showIcon) ...[
                    SizedBox.square(
                      dimension: 32,
                      child: Div(
                        style: .new(iconSize: 32, iconColor: skin.accent, color: skin.accent),
                        child: icon,
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 18),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: .new(color: skin.ink, fontSize: 14, lineHeight: 1.4)),
                        if (summary != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            summary,
                            style: .new(
                              color: Color(skin.dark ? 0xffbcbcbc : 0xff666666),
                              fontSize: 12,
                              lineHeight: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
