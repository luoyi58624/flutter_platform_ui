import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../components.dart';
import 'skin.dart';

/// 同一外框供文本、搜索、数字编辑器使用；不会替换编辑状态或给正文另加焦点。
class InputFrame {
  InputFrame(
    BuildContext context,
    Style? style, {
    required bool error,
    bool singleLine = true,
    int? fixed,
    bool buttons = false,
  }) {
    final skin = ControlSkin.of(context);
    caret = WinComponents.of(context).caretStyle;
    final aero = skin.aero;
    final scaler = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    local = style?.resolveEnvironment(context);
    // 用户只换底色时，内置文字、图标和边框仍需可辨。未换底色时沿用预设，不重复测亮度。
    final fill = local?.bgColor;
    final luminance = fill == null
        ? null
        : Color.alphaBlend(fill, Div.maybeOf(context)?.currentBgColor ?? skin.paper).computeLuminance();
    Color readable(Color base, {double minimum = 4.5}) {
      if (luminance == null) return base;
      // 黑、白对比度相等的亮度为 sqrt(1.05 × .05) − .05。仅向更易读的一端微调预设。
      final contrast = luminance >= .17912878475 ? const Color(0xff000000) : const Color(0xffffffff);
      for (final amount in const [0.0, .25, .5, .75]) {
        final tone = amount == 0 ? base : Color.lerp(base, contrast, amount)!;
        final fg = tone.computeLuminance() + .05;
        final bg = luminance + .05;
        if (fg >= bg * minimum || bg >= fg * minimum) return tone;
      }
      return contrast;
    }

    final ink = local?.color ?? readable(skin.ink);
    final active = readable(error ? Color(skin.dark ? 0xffff9999 : 0xffbf2727) : skin.accent, minimum: 3);
    final fluent = skin.fluent;
    final font = fluent ? 14.0 : 13.0;
    final stroke = fluent ? 2.0 : 1.0;
    final line = scaler.scale(local?.fontSize ?? font) * (local?.lineHeight ?? 20 / font);
    // 多行框的清除键对齐首行字心，而不是紧贴上边框。
    if (!singleLine) {
      final top = local?.padding?.resolve(Directionality.of(context)).top ?? 4;
      clearTop = math.max(0, top + (line - 22) / 2);
    }
    final height = singleLine
        ? math.max(fluent ? 32.0 : 24.0, line + (fluent ? 10 : 4))
        : fixed == null
        ? null
        : fixed * line + 8;
    hint = readable(Color(skin.dark ? 0xffb1b1b1 : 0xff707070));
    final focused = Style(
      border: Border.all(borderColor: active, borderWidth: stroke),
      outline: aero ? Outline(outlineColor: active, outlineWidth: 1) : null,
    );
    // 浅色平面没有 Aero 的内凹阴影，边框自身需要与白色编辑区和工具栏背景区分。
    final edge = readable(aero || skin.dark ? skin.edge : const Color(0xff858585), minimum: 3);
    frame = Style(
      options: const StyleOptions(pixelSnap: true),
      width: '100%',
      height: height,
      minHeight: 24,
      // 桌面搜索和设置使用更高的单行框。整行（含前后缀和清除按钮）共享同一字心。
      alignment: singleLine ? Alignment.center : null,
      fontSize: font,
      lineHeight: 20 / font,
      iconSize: 14,
      padding: buttons
          ? EdgeInsetsDirectional.only(start: fluent ? 9 : 5, end: fluent ? 3 : 1)
          : EdgeInsets.symmetric(
              horizontal: aero
                  ? 5
                  : fluent
                  ? 11
                  : 6,
              vertical: singleLine ? 0 : 4,
            ),
      bgColor: skin.paper,
      color: ink,
      iconColor: ink,
      border: Border.all(borderColor: error ? active : edge, borderWidth: stroke),
      borderRadius: aero ? BorderRadius.circular(2) : BorderRadius.zero,
      boxShadow: aero ? skin.relief(pressed: true) : null,
      onHover: Style(
        border: Border.all(
          borderColor: error || aero
              ? active
              : fluent
              ? ink
              : readable(skin.muted, minimum: 3),
          borderWidth: stroke,
        ),
      ),
      onFocus: focused,
      onFocusWithin: focused,
      onDisabled: Style(
        bgColor: Color(skin.dark ? 0xff353535 : 0xfff0f0f0),
        color: skin.muted,
        cursor: SystemMouseCursors.forbidden,
        border: Border.all(borderColor: skin.edge, borderWidth: stroke),
        boxShadow: const [],
      ),
    ).merge(style);
  }

  late final Style? local;
  late final CaretStyle? caret;
  late final Style frame;
  late final Color hint;
  double clearTop = 0;

  /// 附属按钮要在编辑根外读取约束，防止首帧把 padding 算两次。
  double width(BoxConstraints box) {
    final available = box.maxWidth;
    final requested = Style.resolveLength(local?.width, available) ?? available;
    final limit = Style.resolveLength(local?.maxWidth, available) ?? available;
    return box.constrainWidth(math.min(requested, limit));
  }
}
