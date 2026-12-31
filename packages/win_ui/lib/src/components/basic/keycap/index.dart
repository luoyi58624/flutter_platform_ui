import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/style.dart' as core;
import 'package:core_widgets/flutter_widgets.dart';

import '../repeat_button/index.dart';
import '../../skin/index.dart';

/// 功能键、普通输入键和主要确认键。颜色跟随应用与高对比度预设。
enum WinKeyTone { function, normal, accent }

/// 触摸键盘、拨号键和计算器可用的单个键帽。可独立使用，也可随 WinUniformGrid 等分伸展。
/// 设置 [repeat] 后长按按间隔触发，松开不补发一次。传入 null 回调即为禁用。
class const WinKeycap({
  super.key,
  required final Object child,
  required final VoidCallback? onPressed,
  final WinKeyTone tone = WinKeyTone.normal,
  final String? semanticLabel,
  final bool repeat = false,
  final FocusNode? focusNode,
  final core.Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final accent = tone == WinKeyTone.accent;
    final number = tone == WinKeyTone.normal;
    final ink = accent ? skin.onAccent : skin.ink;
    final fill = accent
        ? skin.accent
        : skin.contrast
        ? skin.paper
        : skin.dark
        ? Color(number ? 0xff3b3b3b : 0xff323232)
        : Color(number ? 0xffffffff : 0xfff9f9f9);
    final edge = skin.contrast ? ink : Color(skin.dark ? 0x33000000 : 0x1b000000);
    core.Style phase(double amount) {
      final background = Color.lerp(fill, ink, amount)!;
      return core.Style(
        bgColor: background,
        color: ink,
        iconColor: ink,
        border: core.Border.all(borderColor: edge),
        boxShadow: const [],
      );
    }

    final base = core.Style(
      alignment: Alignment.center,
      minWidth: 36,
      minHeight: 28,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      fontSize: number ? 18 : 15,
      lineHeight: 1.2,
      cursor: SystemMouseCursors.basic,
      bgColor: fill,
      color: ink,
      iconColor: ink,
      borderRadius: BorderRadius.circular(4),
      border: core.Border.all(borderColor: edge),
      boxShadow: [core.BoxShadow(color: Color(skin.dark ? 0x55000000 : 0x14000000), offset: const Offset(0, .8))],
      onHover: phase(accent ? .11 : .06),
      onTap: phase(accent ? .18 : .12),
      onFocusVisible: core.Style(
        outline: skin.focus.outline?.copyWith(outlineOffset: -2, outlineColor: accent ? ink : skin.accent),
      ),
      onDisabled: core.Style(color: skin.muted, iconColor: skin.muted, bgColor: skin.paper, opacity: .65),
    ).merge(style);
    return repeat
        ? WinRepeatButton(
            onPressed: onPressed,
            semanticLabel: semanticLabel,
            focusNode: focusNode,
            style: base,
            child: child,
          )
        : Button(
            onTap: onPressed == null ? null : (_) => onPressed!(),
            disabled: onPressed == null,
            semanticLabel: semanticLabel,
            focusNode: focusNode,
            style: base,
            child: child,
          );
  }
}
