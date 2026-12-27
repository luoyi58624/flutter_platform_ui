import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components.dart';

/// 调色板只记录当前窗口的外观、亮度和强调色，不持有焦点或控件状态。
@immutable
class ControlSkin {
  ControlSkin.of(BuildContext context)
    : fluent = WinFluent.of(context),
      contrast = MediaQuery.maybeHighContrastOf(context) ?? false,
      aero = WinComponents.of(context).win7 && !WinFluent.of(context),
      dark = ThemeModeProvider.isDark(context),
      accent = Div.maybeOf(context)?.primary ?? const Color(0xff0078d4);

  final bool aero, fluent, contrast;
  final bool dark;
  final Color accent;

  Color get ink => contrast ? Color(dark ? 0xffffffff : 0xff000000) : Color(dark ? 0xfff5f5f5 : 0xff101010);
  Color get muted => contrast ? Color(dark ? 0xffcccccc : 0xff444444) : Color(dark ? 0xff999999 : 0xff767676);
  Color get edge => contrast
      ? ink
      : Color(
          dark
              ? 0xff777777
              : aero
              ? 0xff898989
              : 0xffadadad,
        );
  Color get paper => Color(dark ? (contrast ? 0xff000000 : 0xff292929) : 0xffffffff);
  Color get onAccent => accent.computeLuminance() > .35 ? const Color(0xff101010) : const Color(0xffffffff);

  /// 品牌强调色可能过亮或过深。用于小字时向当前前景色靠近，而非改变整套个性化配色。
  Color get link {
    final background = paper.computeLuminance() + .05;
    for (final amount in const [0.0, .12, .25, .4, .6]) {
      final value = amount == 0 ? accent : Color.lerp(accent, ink, amount)!;
      final foreground = value.computeLuminance() + .05;
      if (foreground >= 4.5 * background || background >= 4.5 * foreground) return value;
    }
    return ink;
  }

  /// Aero 内缘高光和反向阴影。内凹用于文本框与按下状态。
  List<BoxShadow> relief({bool pressed = false}) {
    final highlight = Color(dark ? 0x35ffffff : 0xbfffffff);
    final shade = Color(dark ? 0x70000000 : 0x3b000000);
    return [
      BoxShadow(color: pressed ? shade : highlight, offset: const Offset(1, 1), inset: true),
      BoxShadow(color: pressed ? highlight : shade, offset: const Offset(-1, -1), inset: true),
    ];
  }

  Style get focus => Style(
    outline: Outline(
      outlineColor: aero ? ink : accent,
      outlineStyle: aero ? BorderStyle.dotted : BorderStyle.solid,
      outlineWidth: contrast ? 2 : 1,
      outlineOffset: 1,
    ),
  );

  static const transition = [
    Transition.fields({.bgColor, .border}, Duration(milliseconds: 80)),
  ];
}
