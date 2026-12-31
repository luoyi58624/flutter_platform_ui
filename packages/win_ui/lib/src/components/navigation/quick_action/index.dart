import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/style.dart' as core show Outline, Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// 操作中心、网络等浮层中的矩形快速操作。左上放符号，题注贴底对齐。
///
/// [value] 为 null 是普通命令，传入布尔值则表示一个受控开关。组件不会私自修改
/// 开关状态，也不保存应用业务。尺寸过小时只绘制符号，仍保留读屏名称与提示。
class const WinQuickAction({
  super.key,
  required final WinSymbol icon,
  required final String label,
  final bool? value,
  final VoidCallback? onPressed,
  final String? tooltip,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final fill = value == true
        ? skin.accent
        : skin.contrast
        ? skin.paper
        : Color(skin.dark ? 0xff454545 : 0xffd4d4d4);
    // 浅黄、青色等自选强调色上，固定白色文字会变得不可读。
    final ink = value == true ? Color(fill.computeLuminance() > .19 ? 0xff000000 : 0xffffffff) : skin.ink;
    final edge = core.Outline(outlineColor: ink, outlineOffset: -2, outlineWidth: 2);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.constrainWidth(box.hasBoundedWidth ? box.maxWidth : 82);
        final height = box.constrainHeight(66);
        final compact = width < 48 || height < 52;
        final iconView = WinIcon(icon, size: 17, color: ink);
        final button = WinCommandButton(
          width: width,
          height: height,
          semanticLabel: label,
          tooltip: tooltip ?? (compact ? label : null),
          onPressed: onPressed,
          focusNode: focusNode,
          style: core.Style(
            color: ink,
            bgColor: fill,
            outline: skin.contrast ? edge : null,
            onHover: core.Style(
              outline: edge.copyWith(outlineColor: ink.withValues(alpha: skin.contrast ? 1 : .48)),
              bgColor: Color.lerp(fill, ink, .07),
            ),
            onTap: core.Style(outline: edge, bgColor: Color.lerp(fill, ink, .17)),
            onFocusVisible: core.Style(outline: edge),
          ),
          child: ExcludeSemantics(
            child: compact
                ? Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: iconView),
                  )
                : Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 4, 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconView,
                        Expanded(
                          child: Div(
                            style: .new(
                              alignment: AlignmentDirectional.bottomStart.resolve(Directionality.of(context)),
                            ),
                            child: Text(
                              label,
                              style: .new(
                                fontSize: 12,
                                lineHeight: 1.15,
                                color: ink,
                                maxLines: height < 64 ? 1 : 2,
                                textOverflow: .ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        );
        return value == null
            ? button
            : Div(
                semantics: .new(toggled: value),
                child: button,
              );
      },
    );
  }
}
